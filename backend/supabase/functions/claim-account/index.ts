// First-time password setup for the two household accounts. Callable with the anon key (no user session).
//   { account: "abdelrahman"|"reem", action: "status" }                    -> { claimed: bool }
//   { account: ..., action: "set_password", password }                    -> { ok: true } | 409 if already claimed
import { corsHeaders, errorResponse, HttpError, json } from "../_shared/cors.ts";

const ACCOUNTS: Record<string, string> = {
  abdelrahman: "abdelrahman@kitchen.orderjarz.com",
  reem: "reem@kitchen.orderjarz.com",
};

function mustEnv(k: string): string {
  const v = Deno.env.get(k);
  if (!v) throw new HttpError(500, "config", `Missing env ${k}.`);
  return v;
}

interface AdminUser {
  id: string;
  email?: string;
  app_metadata?: Record<string, unknown>;
}

async function findUser(email: string): Promise<AdminUser> {
  const base = mustEnv("SUPABASE_URL");
  const key = mustEnv("SUPABASE_SERVICE_ROLE_KEY");
  const res = await fetch(`${base}/auth/v1/admin/users?per_page=50`, {
    headers: { Authorization: `Bearer ${key}`, apikey: key },
  });
  if (!res.ok) throw new HttpError(500, "auth_admin", `User lookup failed (${res.status}).`);
  const data = await res.json();
  const users: AdminUser[] = Array.isArray(data) ? data : (data.users ?? []);
  const u = users.find((x) => x.email?.toLowerCase() === email);
  if (!u) throw new HttpError(404, "no_account", "Account not found.");
  return u;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  try {
    if (req.method !== "POST") throw new HttpError(405, "method", "Use POST.");
    let body: Record<string, unknown>;
    try {
      const b = await req.json();
      if (!b || typeof b !== "object" || Array.isArray(b)) throw new Error();
      body = b as Record<string, unknown>;
    } catch {
      throw new HttpError(400, "bad_json", "Body must be a JSON object.");
    }
    const account = typeof body.account === "string" ? body.account : "";
    const email = ACCOUNTS[account];
    if (!email) throw new HttpError(400, "bad_input", "Unknown account.");
    const user = await findUser(email);
    const claimed = user.app_metadata?.claimed === true;

    if (body.action === "status") return json({ claimed });
    if (body.action !== "set_password") throw new HttpError(400, "bad_input", "Unknown action.");

    const pw = body.password;
    if (typeof pw !== "string" || pw.length < 8 || pw.length > 72) {
      throw new HttpError(400, "bad_password", "Password must be 8 to 72 characters.");
    }
    if (claimed) throw new HttpError(409, "already_claimed", "This account already has a password.");

    const key = mustEnv("SUPABASE_SERVICE_ROLE_KEY");
    const res = await fetch(`${mustEnv("SUPABASE_URL")}/auth/v1/admin/users/${user.id}`, {
      method: "PUT",
      headers: { Authorization: `Bearer ${key}`, apikey: key, "Content-Type": "application/json" },
      body: JSON.stringify({ password: pw, app_metadata: { ...(user.app_metadata ?? {}), claimed: true } }),
    });
    if (!res.ok) throw new HttpError(500, "auth_admin", `Could not set the password (${res.status}).`);
    return json({ ok: true });
  } catch (e) {
    return errorResponse(e);
  }
});
