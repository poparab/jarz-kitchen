// Web push subscriptions of the signed-in user (Authorization: Bearer <user JWT>).
//   GET    /push-subscribe/vapid     -> { publicKey }                       (VAPID public key from env)
//   GET    /push-subscribe           -> { subscriptions: [{endpoint, kinds, lang, person}] }  (the caller's)
//   POST   /push-subscribe           {endpoint, keys:{p256dh, auth}, kinds[], lang?}  upsert for the caller
//   POST   /push-subscribe/unsubscribe  {endpoint}   (same as DELETE, for clients that cannot send a DELETE body)
//   DELETE /push-subscribe           {endpoint}
//   POST   /push-subscribe/test      {endpoint?}  sends a test push right now to the caller's device(s)
import { corsHeaders as baseCors, errorResponse, HttpError } from "../_shared/cors.ts";
import { adminClient, authenticate } from "../_shared/handler.ts";
import { deliver, SUB_COLUMNS, type SubRow, vapidFromEnv } from "../_shared/push_io.ts";
import { isKind, testMsg } from "../_shared/reminders.ts";

const CORS = { ...baseCors, "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS" };

function reply(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json" } });
}

async function readBody(req: Request): Promise<Record<string, unknown>> {
  try {
    const b = await req.json();
    if (b && typeof b === "object" && !Array.isArray(b)) return b as Record<string, unknown>;
  } catch { /* fall through */ }
  throw new HttpError(400, "bad_json", "Body must be a JSON object.");
}

function str(v: unknown, name: string, max: number): string {
  if (typeof v !== "string" || !v || v.length > max) throw new HttpError(400, "bad_input", `'${name}' must be a non-empty string (max ${max}).`);
  return v;
}

function endpointOf(v: unknown): string {
  const e = str(v, "endpoint", 1000);
  let u: URL;
  try {
    u = new URL(e);
  } catch {
    throw new HttpError(400, "bad_input", "'endpoint' must be a URL.");
  }
  if (u.protocol !== "https:") throw new HttpError(400, "bad_input", "'endpoint' must be https.");
  return e;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  try {
    const path = new URL(req.url).pathname.replace(/^\/push-subscribe/, "").replace(/\/+$/, "");

    if (req.method === "GET" && path === "/vapid") {
      const k = Deno.env.get("VAPID_PUBLIC_KEY");
      if (!k) throw new HttpError(500, "config", "VAPID_PUBLIC_KEY is not set on the server.");
      return reply({ publicKey: k });
    }

    const a = await authenticate(req);
    const admin = adminClient();

    if (req.method === "GET" && path === "") {
      const { data, error } = await admin.from("push_subscriptions").select("endpoint, kinds, lang, person").eq("user_id", a.userId);
      if (error) throw new HttpError(500, "db", error.message);
      return reply({ subscriptions: data ?? [] });
    }

    if ((req.method === "DELETE" && path === "") || (req.method === "POST" && path === "/unsubscribe")) {
      const b = await readBody(req);
      const endpoint = endpointOf(b.endpoint);
      const { error } = await admin.from("push_subscriptions").delete().eq("endpoint", endpoint).eq("household_id", a.householdId);
      if (error) throw new HttpError(500, "db", error.message);
      return reply({ ok: true });
    }

    if (req.method === "POST" && path === "") {
      const b = await readBody(req);
      const endpoint = endpointOf(b.endpoint);
      const keys = (b.keys && typeof b.keys === "object" ? b.keys : {}) as Record<string, unknown>;
      const p256dh = str(keys.p256dh, "keys.p256dh", 200);
      const auth = str(keys.auth, "keys.auth", 100);
      const kinds = Array.isArray(b.kinds) ? [...new Set(b.kinds.filter(isKind))] : [];
      const lang = b.lang === "ar" ? "ar" : "en";
      // Service role on purpose: the same browser endpoint may move between accounts on one device.
      const { error } = await admin.from("push_subscriptions").upsert({
        household_id: a.householdId,
        user_id: a.userId,
        person: a.person,
        endpoint,
        p256dh,
        auth,
        kinds,
        lang,
        failures: 0,
      }, { onConflict: "endpoint" });
      if (error) throw new HttpError(500, "db", error.message);
      return reply({ ok: true, kinds, lang });
    }

    if (req.method === "POST" && path === "/test") {
      const b = await readBody(req).catch(() => ({} as Record<string, unknown>));
      let q = admin.from("push_subscriptions").select(SUB_COLUMNS).eq("user_id", a.userId);
      if (typeof b.endpoint === "string") q = q.eq("endpoint", b.endpoint);
      const { data, error } = await q;
      if (error) throw new HttpError(500, "db", error.message);
      const subs = (data ?? []) as SubRow[];
      if (!subs.length) throw new HttpError(404, "no_subscription", "No subscription for this device. Enable reminders first.");
      const vapid = vapidFromEnv();
      let ok = 0, failed = 0;
      for (const lang of ["en", "ar"] as const) {
        const group = subs.filter((s) => s.lang === lang);
        if (!group.length) continue;
        const r = await deliver(admin, group, testMsg(lang), vapid);
        ok += r.ok;
        failed += r.gone + r.transient;
      }
      return reply({ sent: ok, failed });
    }

    throw new HttpError(404, "not_found", "Unknown route.");
  } catch (e) {
    const r = errorResponse(e);
    for (const [k, v] of Object.entries(CORS)) r.headers.set(k, v);
    return r;
  }
});
