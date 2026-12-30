// Called by the server cron every 10 minutes:
//   curl -X POST -H "Authorization: Bearer $ANON_KEY" -H "x-cron-secret: $CRON_SECRET" .../functions/v1/send-reminders
// (the Bearer anon key only satisfies the edge router's JWT check; the real gate is x-cron-secret).
// `?dry=1[&now=2026-12-11T15:00:00Z]` returns what would be sent without sending or recording anything.
// Reads with the service role. Time zone Africa/Cairo. Due-time rules and texts: _shared/reminders.ts.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { corsHeaders, errorResponse, HttpError } from "../_shared/cors.ts";
import { adminClient } from "../_shared/handler.ts";
import { deliver, SUB_COLUMNS, type SubRow, vapidFromEnv } from "../_shared/push_io.ts";
import {
  addDays, type BagLite, type DishLite, type Due, dinnerMsg, eveningMsg, fixedDue, type Lang, type Msg, planWeekMsg,
  prepDue, type PrepDue, prepMsg, type SessionRow, wantsDue, ymdOfStored,
} from "../_shared/reminders.ts";

function sameSecret(a: string, b: string): boolean {
  if (!a || !b || a.length !== b.length) return false;
  let d = 0;
  for (let i = 0; i < a.length; i++) d |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return d === 0;
}

/** Builds the message of one due item for a device's language and chosen kinds, or null when there is nothing to say. */
type Builder = (lang: Lang, kinds: readonly string[]) => Msg | null;

async function builderFor(admin: SupabaseClient, hid: string, due: Due | PrepDue): Promise<Builder | null> {
  const target = due.target;
  const near = (col: string) => ({ from: `${addDays(target, -2)}T00:00:00Z`, to: `${addDays(target, 2)}T00:00:00Z`, col });

  const plannedDishes = async (slot: "dinner" | "breakfast") => {
    const w = near("day");
    const { data, error } = await admin.from("plan_entries").select("dish_id, free_text, day")
      .eq("household_id", hid).eq("slot", slot).eq("status", "planned").eq("deleted", false)
      .gte("day", w.from).lte("day", w.to);
    if (error) throw new HttpError(500, "db", error.message);
    const rows = (data ?? []).filter((r: { day: string }) => ymdOfStored(r.day) === target) as
      Array<{ dish_id: string | null; free_text: string | null }>;
    const ids = [...new Set(rows.map((r) => r.dish_id).filter((x): x is string => !!x))];
    let dishes: Array<DishLite & { id: string }> = [];
    if (ids.length) {
      const d = await admin.from("dishes").select("id, name, name_ar, service_json").in("id", ids).eq("deleted", false);
      if (d.error) throw new HttpError(500, "db", d.error.message);
      dishes = (d.data ?? []) as typeof dishes;
    }
    return { rows, dishes };
  };

  switch (due.kind) {
    case "dinner_setout": {
      const { rows, dishes } = await plannedDishes("dinner");
      const row = rows.find((r) => r.dish_id && dishes.some((d) => d.id === r.dish_id)) ?? rows.find((r) => r.free_text);
      if (!row) return null;
      const dish = dishes.find((d) => d.id === row.dish_id) ?? null;
      return (lang) => dinnerMsg(lang, dish, row.free_text);
    }
    case "evening": {
      const w = near("cook_day");
      const { data, error } = await admin.from("freezer_bags").select("label, at_thaw, cook_day")
        .eq("household_id", hid).eq("status", "frozen").eq("location", "freezer").eq("deleted", false)
        .not("cook_day", "is", null).gte("cook_day", w.from).lte("cook_day", w.to);
      if (error) throw new HttpError(500, "db", error.message);
      const bags = (data ?? []).filter((b: { cook_day: string }) => ymdOfStored(b.cook_day) === target) as BagLite[];
      const { dishes } = await plannedDishes("breakfast");
      if (!bags.length && !dishes.length) return null;
      return (lang, kinds) => eveningMsg(lang, kinds.includes("thaw") ? bags : [], kinds.includes("breakfast") ? dishes : []);
    }
    case "prep_start": {
      const p = due as PrepDue;
      return (lang) => prepMsg(lang, p.sessionKind, p.startAt);
    }
    case "plan_week":
      return (lang) => planWeekMsg(lang);
  }
  return null;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    if (req.method !== "POST" && req.method !== "GET") throw new HttpError(405, "method", "Use POST.");
    const expected = Deno.env.get("CRON_SECRET") ?? "";
    if (!expected) throw new HttpError(500, "config", "CRON_SECRET is not set on the server.");
    if (!sameSecret(req.headers.get("x-cron-secret") ?? "", expected)) throw new HttpError(401, "unauthorized", "Bad cron secret.");

    const url = new URL(req.url);
    const dry = url.searchParams.get("dry") === "1";
    const nowParam = dry ? url.searchParams.get("now") : null;
    const now = nowParam ? new Date(nowParam) : new Date();
    if (isNaN(now.getTime())) throw new HttpError(400, "bad_input", "'now' must be an ISO date.");

    const admin = adminClient();
    const { data: subData, error: se } = await admin.from("push_subscriptions").select(SUB_COLUMNS);
    if (se) throw new HttpError(500, "db", se.message);
    const subs = (subData ?? []) as SubRow[];
    const report: Array<Record<string, unknown>> = [];
    if (!subs.length) return new Response(JSON.stringify({ now: now.toISOString(), subscriptions: 0, items: report }), { headers: { ...corsHeaders, "Content-Type": "application/json" } });

    const vapid = dry ? null : vapidFromEnv();
    const fixed = fixedDue(now);
    const wantsPrep = subs.some((s) => s.kinds.includes("prep_start"));
    let sessions: Array<SessionRow & { household_id: string }> = [];
    if (wantsPrep) {
      const from = new Date(now.getTime() - 3 * 86400_000).toISOString();
      const to = new Date(now.getTime() + 3 * 86400_000).toISOString();
      const r = await admin.from("prep_sessions").select("id, household_id, day, kind, start_at").eq("deleted", false).gte("day", from).lte("day", to);
      if (r.error) throw new HttpError(500, "db", r.error.message);
      sessions = (r.data ?? []) as typeof sessions;
    }

    const households = [...new Set(subs.map((s) => s.household_id))];
    for (const hid of households) {
      const hsubs = subs.filter((s) => s.household_id === hid);
      const dues: Array<Due | PrepDue> = [...fixed, ...prepDue(now, sessions.filter((s) => s.household_id === hid))]
        .filter((d) => hsubs.some((s) => wantsDue(s.kinds, d.kind)));
      for (const due of dues) {
        const build = await builderFor(admin, hid, due);
        if (!build) {
          report.push({ kind: due.kind, ref: due.ref, skipped: "nothing to say" });
          continue;
        }
        for (const person of ["him", "her"] as const) {
          const targets = hsubs.filter((s) => s.person === person && wantsDue(s.kinds, due.kind));
          // Devices that get the same text are sent together.
          const groups = new Map<string, { msg: Msg; subs: SubRow[] }>();
          for (const s of targets) {
            const msg = build(s.lang === "ar" ? "ar" : "en", s.kinds);
            if (!msg) continue;
            const key = JSON.stringify(msg);
            const g = groups.get(key);
            if (g) g.subs.push(s);
            else groups.set(key, { msg, subs: [s] });
          }
          if (!groups.size) continue;
          if (dry) {
            report.push({ kind: due.kind, ref: due.ref, person, devices: targets.length, messages: [...groups.values()].map((g) => g.msg) });
            continue;
          }
          // Claim first (unique key), so overlapping ticks cannot double-send.
          const claim = await admin.from("push_sent").upsert(
            { household_id: hid, kind: due.kind, ref: due.ref, person },
            { onConflict: "household_id,kind,ref,person", ignoreDuplicates: true },
          ).select("kind");
          if (claim.error) throw new HttpError(500, "db", claim.error.message);
          if (!claim.data?.length) {
            report.push({ kind: due.kind, ref: due.ref, person, skipped: "already sent" });
            continue;
          }
          let ok = 0, gone = 0, transient = 0;
          for (const g of groups.values()) {
            const r = await deliver(admin, g.subs, g.msg, vapid!);
            ok += r.ok;
            gone += r.gone;
            transient += r.transient;
          }
          // Only transient errors and nothing delivered: free the claim so the next tick (still in the window) retries.
          if (ok === 0 && transient > 0) {
            await admin.from("push_sent").delete().eq("household_id", hid).eq("kind", due.kind).eq("ref", due.ref).eq("person", person);
          }
          report.push({ kind: due.kind, ref: due.ref, person, ok, gone, transient });
        }
      }
    }

    if (!dry) {
      const old = new Date(now.getTime() - 30 * 86400_000).toISOString();
      await admin.from("push_sent").delete().lt("sent_at", old);
    }
    return new Response(JSON.stringify({ now: now.toISOString(), dry, subscriptions: subs.length, items: report }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (e) {
    return errorResponse(e);
  }
});
