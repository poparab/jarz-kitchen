// Edge-runtime main router (slim version of the official supabase self-host main/index.ts).
// Traefik strips /functions/v1, so the path arrives as /<function-name>[/...].
// Verifies the caller's JWT (HS256, signed with JWT_SECRET: anon key, service key or a GoTrue user token),
// then forwards to a user worker for ./<function-name>/index.ts. Each function still authenticates the
// user and checks household membership itself (see _shared/handler.ts).
import * as jose from "https://deno.land/x/jose@v4.14.4/index.ts";

const JWT_SECRET = Deno.env.get("JWT_SECRET") ?? "";
const VERIFY_JWT = Deno.env.get("VERIFY_JWT") !== "false";
const FUNCTIONS_ROOT = "/home/deno/functions";
const KNOWN = new Set(["import-recipe", "tag-prep-steps", "weekly-review", "dish-scout", "claim-account", "push-subscribe", "send-reminders"]);
const WORKER_MEMORY_MB = 128;
const WORKER_TIMEOUT_MS = 150_000;

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, GET, DELETE, OPTIONS",
};

function reply(status: number, body: unknown, extra: Record<string, string> = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, "Content-Type": "application/json", ...extra },
  });
}

async function validJwt(req: Request): Promise<boolean> {
  const h = req.headers.get("authorization") ?? "";
  const m = h.match(/^Bearer\s+(.+)$/i);
  if (!m || !JWT_SECRET) return false;
  try {
    await jose.jwtVerify(m[1], new TextEncoder().encode(JWT_SECRET), { algorithms: ["HS256"] });
    return true;
  } catch {
    return false;
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    // Echo what the browser asks to send (supabase-js adds headers over time); fall back to the fixed list.
    const asked = req.headers.get("access-control-request-headers");
    return new Response(null, { status: 204, headers: asked ? { ...CORS, "Access-Control-Allow-Headers": asked } : CORS });
  }

  const { pathname } = new URL(req.url);
  const name = pathname.split("/")[1] ?? "";
  if (name === "" || name === "main" || name.startsWith("_") || !/^[A-Za-z0-9_-]+$/.test(name)) {
    return reply(404, { error: "not_found", message: "Function not found." });
  }
  // Only the known functions are served (no filesystem probing: the main worker's sandbox can't stat).
  if (!KNOWN.has(name)) {
    return reply(404, { error: "not_found", message: `Function '${name}' not found.` });
  }

  if (VERIFY_JWT && !(await validJwt(req))) {
    return reply(401, { error: "unauthorized", message: "Invalid or missing JWT." });
  }

  const envVars = Object.entries(Deno.env.toObject());
  // deno-lint-ignore no-explicit-any
  const userWorkers = (globalThis as any).EdgeRuntime.userWorkers;
  for (let attempt = 0; attempt < 3; attempt++) {
    try {
      const worker = await userWorkers.create({
        servicePath: `${FUNCTIONS_ROOT}/${name}`,
        memoryLimitMb: WORKER_MEMORY_MB,
        workerTimeoutMs: WORKER_TIMEOUT_MS,
        noModuleCache: false,
        importMapPath: null,
        envVars,
        context: { supervisor: { requestAbsentTimeoutMs: 60_000 } },
      });
      return await worker.fetch(req);
    } catch (e) {
      const msg = String((e as Error)?.message ?? e);
      console.error(`[main] ${name} attempt ${attempt + 1}: ${msg}`);
      if (attempt === 2 || !/retire|terminat|shutdown/i.test(msg)) {
        return reply(500, { error: "worker_error", message: "Function failed to run." });
      }
    }
  }
  return reply(500, { error: "worker_error", message: "Function failed to run." });
});
