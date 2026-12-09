import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";
import { corsHeaders, errorResponse, HttpError, json } from "./cors.ts";
import { capExceeded, monthKey } from "./cost.ts";
import { type AiImage, type AiOptions, type AiResult, callClaude } from "./ai.ts";

export interface Ctx {
  userId: string;
  householdId: string;
  person: "him" | "her";
  db: SupabaseClient; // acts as the caller (RLS applies)
  /** Calls Claude, re-checks nothing, and records usage so it is logged after the handler finishes. */
  claude: (system: string, user: string, schema?: Record<string, unknown>, opts?: AiOptions) => Promise<AiResult>;
}

export type Body = Record<string, unknown>;

const DEFAULT_CAP_USD = 10;

function mustEnv(k: string): string {
  const v = Deno.env.get(k);
  if (!v) throw new HttpError(500, "config", `Missing env ${k}.`);
  return v;
}

export async function authenticate(req: Request, householdIdHint?: string) {
  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) throw new HttpError(401, "unauthorized", "Missing Authorization header.");
  const db = createClient(mustEnv("SUPABASE_URL"), mustEnv("SUPABASE_ANON_KEY"), {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false },
  });
  const { data: u, error } = await db.auth.getUser();
  if (error || !u.user) throw new HttpError(401, "unauthorized", "Invalid or expired session.");
  const { data: mem, error: me } = await db
    .from("household_members")
    .select("household_id, person")
    .eq("user_id", u.user.id);
  if (me) throw new HttpError(500, "db", me.message);
  const rows = (mem ?? []) as Array<{ household_id: string; person: "him" | "her" }>;
  const row = householdIdHint ? rows.find((r) => r.household_id === householdIdHint) : rows[0];
  if (!row) throw new HttpError(403, "not_member", "You are not a member of a household.");
  return { db, userId: u.user.id, householdId: row.household_id, person: row.person };
}

export function adminClient(): SupabaseClient {
  return createClient(mustEnv("SUPABASE_URL"), mustEnv("SUPABASE_SERVICE_ROLE_KEY"), {
    auth: { persistSession: false },
  });
}

/** Throws HTTP 402 when this month's spend has reached the household cap. */
export async function enforceCap(admin: SupabaseClient, householdId: string, month = monthKey()) {
  const { data: s } = await admin.from("ai_settings").select("monthly_cap_usd").eq("household_id", householdId)
    .maybeSingle();
  const cap = Number(s?.monthly_cap_usd ?? DEFAULT_CAP_USD);
  const { data: rows, error } = await admin.from("ai_usage").select("usd").eq("household_id", householdId)
    .eq("month", month);
  if (error) throw new HttpError(500, "db", error.message);
  const spent = (rows ?? []).reduce((a: number, r: { usd: number | string }) => a + Number(r.usd), 0);
  if (capExceeded(spent, cap)) {
    throw new HttpError(
      402,
      "cap_exceeded",
      `Monthly AI budget reached ($${spent.toFixed(2)} of $${cap.toFixed(2)}). Raise ai_settings.monthly_cap_usd or wait for next month.`,
    );
  }
}

/**
 * Wraps a function: CORS, POST only, JSON body, auth + membership, cap check BEFORE the model call,
 * usage logging AFTER. `fn` returns the JSON response body.
 */
export function serveAi(fnName: string, fn: (ctx: Ctx, body: Body) => Promise<unknown>) {
  Deno.serve(async (req) => {
    if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
    try {
      if (req.method !== "POST") throw new HttpError(405, "method", "Use POST.");
      let body: Body;
      try {
        const b = await req.json();
        if (!b || typeof b !== "object" || Array.isArray(b)) throw new Error();
        body = b as Body;
      } catch {
        throw new HttpError(400, "bad_json", "Body must be a JSON object.");
      }
      const hint = typeof body.householdId === "string" ? body.householdId : undefined;
      const a = await authenticate(req, hint);
      const admin = adminClient();
      await enforceCap(admin, a.householdId);

      const used: AiResult[] = [];
      const ctx: Ctx = {
        ...a,
        claude: async (s, u, sc, o) => {
          const r = await callClaude(s, u, sc, o);
          used.push(r);
          return r;
        },
      };
      try {
        const out = await fn(ctx, body);
        return json(out);
      } finally {
        if (used.length) {
          const month = monthKey();
          const { error } = await admin.from("ai_usage").insert(used.map((r) => ({
            household_id: a.householdId,
            month,
            function: fnName,
            input_tokens: r.inputTokens,
            output_tokens: r.outputTokens,
            usd: r.usd,
          })));
          if (error) console.error("usage log failed", error.message);
        }
      }
    } catch (e) {
      return errorResponse(e);
    }
  });
}

// ---------- input validation helpers ----------
export function reqString(b: Body, k: string, max = 200_000): string {
  const v = b[k];
  if (typeof v !== "string" || !v.trim()) throw new HttpError(400, "bad_input", `'${k}' must be a non-empty string.`);
  if (v.length > max) throw new HttpError(413, "too_large", `'${k}' is too long (max ${max} chars).`);
  return v;
}

export function optImages(b: Body): AiImage[] {
  const v = b.photoBase64;
  if (v === undefined || v === null || v === "") return [];
  if (typeof v !== "string") throw new HttpError(400, "bad_input", "'photoBase64' must be a base64 string.");
  let mediaType = "image/jpeg";
  let data = v;
  const m = v.match(/^data:(image\/[a-z+.-]+);base64,(.*)$/s);
  if (m) {
    mediaType = m[1];
    data = m[2];
  }
  if (data.length > 7_000_000) throw new HttpError(413, "too_large", "Photo is too large (max ~5 MB).");
  return [{ mediaType, base64: data }];
}
