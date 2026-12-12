// Shared I/O for the two push functions: VAPID settings from env, sending to stored subscriptions
// and the bookkeeping that goes with it (delete dead endpoints, count failures).
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";
import { HttpError } from "./cors.ts";
import type { Msg } from "./reminders.ts";
import { sendWebPush, type Vapid } from "./webpush.ts";

export interface SubRow {
  id: string;
  household_id: string;
  user_id: string;
  person: "him" | "her";
  endpoint: string;
  p256dh: string;
  auth: string;
  kinds: string[];
  lang: "en" | "ar";
  failures: number;
}

export const SUB_COLUMNS = "id, household_id, user_id, person, endpoint, p256dh, auth, kinds, lang, failures";
const MAX_FAILURES = 20;

export function vapidFromEnv(): Vapid {
  const publicKey = Deno.env.get("VAPID_PUBLIC_KEY") ?? "";
  const privateKey = Deno.env.get("VAPID_PRIVATE_KEY") ?? "";
  const subject = Deno.env.get("VAPID_SUBJECT") ?? "";
  if (!publicKey || !privateKey || !subject) {
    throw new HttpError(500, "config", "VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY and VAPID_SUBJECT must be set (see backend/selfhost/README.md, Web push).");
  }
  return { publicKey, privateKey, subject };
}

export interface SendOutcome {
  ok: number;
  gone: number;
  transient: number;
}

/** Sends [msg] to each subscription. 404/410 deletes the row; other errors bump `failures`; success resets it. */
export async function deliver(admin: SupabaseClient, subs: SubRow[], msg: Msg, vapid: Vapid): Promise<SendOutcome> {
  const out: SendOutcome = { ok: 0, gone: 0, transient: 0 };
  await Promise.all(subs.map(async (s) => {
    const r = await sendWebPush(s, { title: msg.title, body: msg.body, url: msg.url, tag: msg.tag }, vapid);
    if (r.ok) {
      out.ok++;
      await admin.from("push_subscriptions").update({ last_ok_at: new Date().toISOString(), failures: 0 }).eq("id", s.id);
    } else if (r.gone) {
      out.gone++;
      await admin.from("push_subscriptions").delete().eq("id", s.id);
    } else {
      out.transient++;
      console.error(`push to ${new URL(s.endpoint).host} failed: ${r.status} ${r.error ?? ""}`);
      if (s.failures + 1 >= MAX_FAILURES) await admin.from("push_subscriptions").delete().eq("id", s.id);
      else await admin.from("push_subscriptions").update({ failures: s.failures + 1 }).eq("id", s.id);
    }
  }));
  return out;
}
