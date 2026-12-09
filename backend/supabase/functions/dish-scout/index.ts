// POST { count: 1-5, traditions?: string[], avoidIds: string[], pantry: string[], avoidNames?: string[], householdId? }
// -> { dishes: DishDraft[] }   (status want_to_try, source scout)
import { HttpError } from "../_shared/cors.ts";
import { type Body, type Ctx, serveAi } from "../_shared/handler.ts";
import { DISH_SHAPE, dishSchema, EXCLUSION_LIST, HOUSEHOLD_RULES, normalizeDish } from "../_shared/rules.ts";

const SYSTEM = `You are the chef + nutritionist + pantry guard for a couple's diet app. Invent NEW dishes they have not cooked yet.

${HOUSEHOLD_RULES}

${DISH_SHAPE}

Rules:
- Use ONLY ingredients from the provided pantry list (names are English; match them loosely) plus water, salt and pepper. If something essential is missing, pick a different dish rather than leaving a gap.
- Never use: ${EXCLUSION_LIST}.
- Restaurant-level flavor: proper sear/char, a great sauce, acid, crunch, salt at the end. Grill-forward, bold heat (heat 2-3 usually).
- Respect the cadence: weeknight dinners <= 20 min active; Friday/Saturday dishes may be medium/hard. Fill prepTasks accordingly (marinades/sauces moved to Friday; acid at_thaw).
- Vary traditions across the requested count; honor "traditions" if given. Do not repeat anything in avoidNames or the same idea as the avoidIds' names (you only get ids; just be original).
- Quantities for the full table (3 portions), metric. Rough per-portion nutrition for her plate.
Use only the 'return_result' tool with {"dishes": [dish draft, ...]} containing exactly 'count' dishes.`;

const SCHEMA = {
  type: "object",
  properties: { dishes: { type: "array", items: dishSchema } },
  required: ["dishes"],
};

function strArray(b: Body, k: string, max: number, required = false): string[] {
  const v = b[k];
  if (v === undefined || v === null) {
    if (required) throw new HttpError(400, "bad_input", `'${k}' is required.`);
    return [];
  }
  if (!Array.isArray(v) || v.length > max || v.some((x) => typeof x !== "string")) {
    throw new HttpError(400, "bad_input", `'${k}' must be an array of at most ${max} strings.`);
  }
  return v as string[];
}

serveAi("dish-scout", async (ctx: Ctx, body: Body) => {
  const count = Number(body.count);
  if (!Number.isInteger(count) || count < 1 || count > 5) {
    throw new HttpError(400, "bad_input", "'count' must be an integer from 1 to 5.");
  }
  const traditions = strArray(body, "traditions", 20);
  const avoidIds = strArray(body, "avoidIds", 500);
  const avoidNames = strArray(body, "avoidNames", 500);
  const pantry = strArray(body, "pantry", 1000, true);
  if (pantry.length === 0) throw new HttpError(400, "bad_input", "'pantry' must not be empty.");
  const user = JSON.stringify({ count, traditions, avoidIds, avoidNames, pantry });
  const r = await ctx.claude(SYSTEM, user, SCHEMA, { maxTokens: 6000 + count * 3000 });
  const raw = (r.data as { dishes?: unknown }).dishes;
  if (!Array.isArray(raw) || raw.length === 0) throw new HttpError(502, "model_error", "Model returned no dishes.");
  const dishes = raw.slice(0, count).map((d) =>
    normalizeDish(d as Record<string, unknown>, { status: "want_to_try", source: "scout", sourceUrl: null })
  );
  return { dishes };
});
