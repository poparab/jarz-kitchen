// POST { name: string, ingredients: IngredientLine[], steps: CookStep[]|string[], mealType?, householdId? }
// -> { prepTasks: PrepTask[] }
import { HttpError } from "../_shared/cors.ts";
import { type Body, type Ctx, serveAi } from "../_shared/handler.ts";
import { DISH_SHAPE, HOUSEHOLD_RULES, prepTaskSchema } from "../_shared/rules.ts";

const SYSTEM = `You split a dish into prep tasks for a Friday/Saturday batch-prep scheduler.

${HOUSEHOLD_RULES}

${DISH_SHAPE}

Rules for PrepTask output:
- Each task is one unit of work with a short imperative title (e.g. "Cut chicken and marinate in yogurt + spices").
- who: "her" for chopping, portioning, packing, washing, cleaning (she preps, cuts, packs and cleans but does not cook); "him" for anything on a burner, grill or oven and knife work needing skill; "either" if both fine.
- when: "friday" (big evening prep: marinades that freeze, sauces, kebab shaping, soup bases, breakfast batches), "saturday" (<= 1 h of work), "day_before" (move/thaw, wash greens), "at_thaw" (acid marinades: lemon/vinegar/lime added when the bag is thawed, never frozen in), "cook_day" (the actual cooking, <= 20 min active on weeknights).
- kind: "hands" (needs a person's hands), "oven", "burner" (the person must stay or the burner is occupied), "passive" (resting, chilling, marinating, simmering unattended).
- minutes: realistic duration of that task. dependsOn: ids of earlier tasks of the same dish. maxWaitMin: set when the wait between a dependency and this task is limited (e.g. cool before blending: 30; marinate then must freeze same evening).
- ids are short snake_case, unique in the dish. Order tasks chronologically. 3-8 tasks per dish. Include exactly one cook_day task chain for the final cooking and keep its total active time realistic.
Use only the 'return_result' tool with {"prepTasks": [PrepTask]}.`;

const SCHEMA = {
  type: "object",
  properties: { prepTasks: { type: "array", items: prepTaskSchema } },
  required: ["prepTasks"],
};

function asArray(b: Body, k: string, required: boolean): unknown[] {
  const v = b[k];
  if (v === undefined && !required) return [];
  if (!Array.isArray(v) || v.length === 0 || v.length > 200) {
    throw new HttpError(400, "bad_input", `'${k}' must be a non-empty array (max 200).`);
  }
  return v;
}

function sanitizeTasks(raw: unknown): Record<string, unknown>[] {
  if (!Array.isArray(raw)) return [];
  const ids = new Set<string>();
  const tasks = raw.filter((t) => t && typeof t === "object").map((t, i) => {
    const o = t as Record<string, unknown>;
    let id = String(o.id ?? `t${i + 1}`);
    while (ids.has(id)) id += "_" + (i + 1);
    ids.add(id);
    return { ...o, id };
  });
  // dependsOn may only point at known ids
  return tasks.map((t) => {
    const dep = Array.isArray(t.dependsOn) ? (t.dependsOn as unknown[]).map(String).filter((d) => ids.has(d) && d !== t.id) : [];
    return { ...t, dependsOn: dep, minutes: Math.max(1, Math.round(Number(t.minutes) || 10)) };
  });
}

serveAi("tag-prep-steps", async (ctx: Ctx, body: Body) => {
  if (typeof body.name !== "string" || !body.name.trim()) throw new HttpError(400, "bad_input", "'name' is required.");
  const ingredients = asArray(body, "ingredients", true);
  const steps = asArray(body, "steps", true);
  const user = JSON.stringify({ name: body.name, mealType: body.mealType ?? null, ingredients, steps });
  if (user.length > 100_000) throw new HttpError(413, "too_large", "Dish is too large.");
  const r = await ctx.claude(SYSTEM, user, SCHEMA, { maxTokens: 3000 });
  const tasks = sanitizeTasks((r.data as { prepTasks?: unknown }).prepTasks);
  if (!tasks.length) throw new HttpError(502, "model_error", "Model returned no prep tasks.");
  return { prepTasks: tasks };
});
