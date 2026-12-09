// Household rules + output shapes used in every system prompt.

export const HOUSEHOLD_RULES = `
HOUSEHOLD (one couple in Giza, Egypt; cook for the table = 3 portions: her 1x + his 2x):
- Hard exclusions: allergies to oats, quinoa, wheat bran/husk, bulgur (watch hidden bran, e.g. the Alexandrian fish coating). No pork or pork stock. No alcohol in cooking (mirin/wine -> rice vinegar + a little honey).
- Him: no minced chicken, no salmon, dislikes mullet (بوري), canned tuna/sardines, chicken liver.
- Her: no molokhia, okra, mushrooms.
- Both: no cabbage in any form (slaw, stir-fried, pickled). Lettuce is fine. For crunch use romaine, salata baladi, pico de gallo, fattoush, kachumber.
- Not available in Egypt for them: capers, scallions/spring onions (use red onion or chives/leek instead).
- Food safety (she is trying to conceive): chicken 74 C, mince 71 C, whole beef/lamb >= 63 C + 3 min rest, fish 63 C, shrimp fully opaque, eggs set; pasteurized cheese only; no raw fish (ceviche, tataki, sushi), no liver, no home-cured fish/basturma/low-temp jerky.
- Fish: low-mercury only: sea bream (دنيس), sea bass (قاروص), tilapia (بلطي), shrimp, calamari; swaps pandora (مرجان), sole (موسى), red mullet (بربوني), cuttlefish (سبيط). Grouper (وقار)/emperor (شعور) at most 1x/week. Avoid Spanish mackerel (دراك), swordfish (أبو سيف), shark (قرش), large tuna. Always give fish its Egyptian Arabic market name.
- Both like spicy food: bold heat is the default. Grill-forward food (kababgy, Lebanese, Turkish, Persian, Argentinian, Peruvian, Portuguese, Korean, Japanese, Indian tandoor) is loved. Restaurant-level flavor, but low-carb base, high protein.
- Metric units only (g, ml, pc, tbsp, tsp, to_taste; temperatures in C).
- Scaling: quantities are for the FULL TABLE (3 portions). Protein standard 750 g raw boneless (500 him / 250 her), or ~1.4 kg bone-in chicken, 1.5 kg bone-in lamb, ~1.7 kg whole fish. His double is a smart double: protein and vegetables/salad double, calorie-dense finishers (olive oil, nuts, cheese, tahini, butter, toum) are ~1.3x across both plates (mark those lines finisher:true).
- Cadence: Friday evening prep (~17:00-20:30), Saturday <= 1 h then chef's night, weeknight dinners <= 20 min active (<= 30 total). Acid marinades (lemon/vinegar/lime) go on at thaw, not into the freezer; oil/spice/yogurt marinades freeze in.
`.trim();

export const EXCLUSION_LIST = `oats, quinoa, bulgur, wheat bran; pork; alcohol (wine, beer, mirin, rum...); cabbage (any form); mushrooms, okra, molokhia (for her); capers; scallions/spring onions; salmon; minced chicken; canned tuna/sardines; raw fish; high-mercury fish (swordfish, shark, king mackerel/دراك, large tuna); chicken liver`;

export const DISH_SHAPE = `
Dish draft JSON (keys are exactly these; omit unknown nullable ones or use null):
{
 "name": string, "nameAr": string|null,
 "mealType": "dinner"|"breakfast"|"snack"|"soup"|"side"|"drink",
 "proteinType": "chicken"|"beef"|"lamb"|"fish"|"shrimp"|"seafood"|"eggs"|"legumes"|"dairy"|"mixed"|"veg"|null,
 "tradition": string|null (Egyptian, Lebanese, Turkish, Persian, Argentinian, Peruvian, Portuguese, Korean, Japanese, Indian, Mexican, Greek, Moroccan, Other),
 "heat": 0-3, "difficulty": "easy"|"medium"|"hard", "activeMin": int, "totalMin": int,
 "equipment": string|null, "summary": string (1-2 sentences, what makes it good),
 "ingredients": [IngredientLine], "steps": [CookStep], "prepTasks": [PrepTask],
 "freezer": {"freezable": bool, "acidAtThaw": bool, "labelNote": string|null, "keepsDaysFridge": int|null},
 "safety": {"herTargetTempC": int|null, "note": string|null},
 "splitNote": string|null (e.g. "500 g him / 250 g her"), "carbSide": string|null,
 "kcalPerPortion": number|null, "proteinPerPortion": number|null, "carbsPerPortion": number|null, "fiberPerPortion": number|null (rough estimate for ONE portion = her plate),
 "costNote": string|null, "tags": [string], "tweakNotes": string|null
}
IngredientLine: {"name": string, "qty": number|null, "unit": "g"|"ml"|"pc"|"tbsp"|"tsp"|"to_taste", "note": string|null, "group": string|null (e.g. "Marinade","Salad","Sauce"), "finisher": bool}
CookStep: {"text": string, "minutes": int|null, "timerLabel": string|null, "tempC": int|null}
PrepTask: {"id": string (short, unique in the dish, e.g. "marinate"), "title": string, "who": "him"|"her"|"either", "when": "friday"|"saturday"|"day_before"|"cook_day"|"at_thaw", "kind": "hands"|"oven"|"burner"|"passive", "minutes": int, "dependsOn": [prepTask ids], "maxWaitMin": int|null}
`.trim();

const ingredientLine = {
  type: "object",
  properties: {
    name: { type: "string" },
    qty: { type: ["number", "null"] },
    unit: { type: ["string", "null"], enum: ["g", "ml", "pc", "tbsp", "tsp", "to_taste", null] },
    note: { type: ["string", "null"] },
    group: { type: ["string", "null"] },
    finisher: { type: "boolean" },
  },
  required: ["name"],
};

const cookStep = {
  type: "object",
  properties: {
    text: { type: "string" },
    minutes: { type: ["integer", "null"] },
    timerLabel: { type: ["string", "null"] },
    tempC: { type: ["integer", "null"] },
  },
  required: ["text"],
};

export const prepTaskSchema = {
  type: "object",
  properties: {
    id: { type: "string" },
    title: { type: "string" },
    who: { type: "string", enum: ["him", "her", "either"] },
    when: { type: "string", enum: ["friday", "saturday", "day_before", "cook_day", "at_thaw"] },
    kind: { type: "string", enum: ["hands", "oven", "burner", "passive"] },
    minutes: { type: "integer" },
    dependsOn: { type: "array", items: { type: "string" } },
    maxWaitMin: { type: ["integer", "null"] },
  },
  required: ["id", "title", "who", "when", "kind", "minutes"],
};

export const dishSchema = {
  type: "object",
  properties: {
    name: { type: "string" },
    nameAr: { type: ["string", "null"] },
    mealType: { type: "string", enum: ["dinner", "breakfast", "snack", "soup", "side", "drink"] },
    proteinType: { type: ["string", "null"] },
    tradition: { type: ["string", "null"] },
    heat: { type: "integer" },
    difficulty: { type: "string", enum: ["easy", "medium", "hard"] },
    activeMin: { type: ["integer", "null"] },
    totalMin: { type: ["integer", "null"] },
    equipment: { type: ["string", "null"] },
    summary: { type: ["string", "null"] },
    ingredients: { type: "array", items: ingredientLine },
    steps: { type: "array", items: cookStep },
    prepTasks: { type: "array", items: prepTaskSchema },
    freezer: {
      type: "object",
      properties: {
        freezable: { type: "boolean" },
        acidAtThaw: { type: "boolean" },
        labelNote: { type: ["string", "null"] },
        keepsDaysFridge: { type: ["integer", "null"] },
      },
    },
    safety: {
      type: "object",
      properties: { herTargetTempC: { type: ["integer", "null"] }, note: { type: ["string", "null"] } },
    },
    splitNote: { type: ["string", "null"] },
    carbSide: { type: ["string", "null"] },
    kcalPerPortion: { type: ["number", "null"] },
    proteinPerPortion: { type: ["number", "null"] },
    carbsPerPortion: { type: ["number", "null"] },
    fiberPerPortion: { type: ["number", "null"] },
    costNote: { type: ["string", "null"] },
    tags: { type: "array", items: { type: "string" } },
    tweakNotes: { type: ["string", "null"] },
  },
  required: ["name", "mealType", "ingredients", "steps"],
};

/** Server-side clean-up so the client always gets the exact seed-dish shape. */
export function normalizeDish(d: Record<string, unknown>, extra: Record<string, unknown>): Record<string, unknown> {
  const arr = (v: unknown) => (Array.isArray(v) ? v : []);
  const heat = Math.max(0, Math.min(3, Math.round(Number(d.heat ?? 1)) || 0));
  return {
    id: "dish-" + crypto.randomUUID().slice(0, 8),
    ...d,
    heat,
    difficulty: ["easy", "medium", "hard"].includes(String(d.difficulty)) ? d.difficulty : "medium",
    components: [],
    ingredients: arr(d.ingredients),
    steps: arr(d.steps),
    prepTasks: arr(d.prepTasks),
    tags: arr(d.tags),
    freezer: d.freezer && typeof d.freezer === "object" ? d.freezer : { freezable: false, acidAtThaw: false },
    safety: d.safety && typeof d.safety === "object" ? d.safety : {},
    ...extra,
  };
}
