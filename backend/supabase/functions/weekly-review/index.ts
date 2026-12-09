// POST <summary object as the body, as the app sends it> (or { summary: object }); householdId optional
// -> { title, body (markdown), swaps: [{dropDishId, reason}], focus: string[] }
import { HttpError } from "../_shared/cors.ts";
import { type Body, type Ctx, serveAi } from "../_shared/handler.ts";
import { HOUSEHOLD_RULES } from "../_shared/rules.ts";

const SYSTEM = `You are the weekly coach for a couple's food-and-training sprint. You receive a compact JSON summary the app computed (weights, ratings, adherence to the plan, training sessions, this week's plan).

${HOUSEHOLD_RULES}

Write the review for BOTH of them (address "you two", mention him or her by name only where the data is specific).
Tone: warm, specific, concrete, never preachy, no guilt. Celebrate real progress with the actual numbers. Trend beats a single weigh-in (weights fluctuate day to day). Never give medical advice beyond "ask your doctor" (supplements, medication, symptoms, blood pressure, fertility and pregnancy questions are for their doctor).
Output via the 'return_result' tool:
- title: one short line (max 60 chars).
- body: markdown, at most ~180 words: 2-4 short paragraphs or bullets (what went well, what to watch, one idea for next week).
- swaps: 0-3 items {dropDishId, reason}; only dishes present in the data's ratings/plan with a low rating (drop/tweak verdicts or low stars) or repeated skips; dropDishId must be copied exactly from the input. Empty array if nothing deserves a swap.
- focus: 1-3 short action phrases for next week (e.g. "Lock Friday prep by 20:30").
Never invent numbers that are not in the input.`;

const SCHEMA = {
  type: "object",
  properties: {
    title: { type: "string" },
    body: { type: "string" },
    swaps: {
      type: "array",
      items: {
        type: "object",
        properties: { dropDishId: { type: "string" }, reason: { type: "string" } },
        required: ["dropDishId", "reason"],
      },
    },
    focus: { type: "array", items: { type: "string" } },
  },
  required: ["title", "body", "swaps", "focus"],
};

/** Keeps only swaps whose dish id appears in the input summary text. */
function filterSwaps(swaps: unknown, summaryJson: string): { dropDishId: string; reason: string }[] {
  if (!Array.isArray(swaps)) return [];
  return swaps
    .filter((s) => s && typeof s.dropDishId === "string" && summaryJson.includes(s.dropDishId))
    .slice(0, 3)
    .map((s) => ({ dropDishId: String(s.dropDishId), reason: String(s.reason ?? "") }));
}

serveAi("weekly-review", async (ctx: Ctx, body: Body) => {
  // The app sends the summary object itself as the body; also accept { summary: {...} }.
  let s: unknown = body.summary;
  if (!s || typeof s !== "object") {
    const { householdId: _h, ...flat } = body;
    s = flat;
  }
  if (!s || typeof s !== "object" || Object.keys(s as object).length === 0) {
    throw new HttpError(400, "bad_input", "Send the weekly summary object as the request body.");
  }
  const text = JSON.stringify(s);
  if (text.length > 60_000) throw new HttpError(413, "too_large", "Summary is too large.");
  const r = await ctx.claude(SYSTEM, text, SCHEMA, { maxTokens: 1500 });
  const o = r.data as { title?: string; body?: string; swaps?: unknown; focus?: unknown };
  return {
    title: String(o.title ?? "Weekly review"),
    body: String(o.body ?? ""),
    swaps: filterSwaps(o.swaps, text),
    focus: Array.isArray(o.focus) ? o.focus.map(String).slice(0, 3) : [],
  };
});
