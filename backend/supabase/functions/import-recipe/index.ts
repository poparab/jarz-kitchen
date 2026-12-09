// POST { kind: "url"|"text"|"photo", input: string, photoBase64?: string, householdId?: string }
// -> { dish, warnings: string[] }
import { HttpError } from "../_shared/cors.ts";
import { type Body, type Ctx, optImages, reqString, serveAi } from "../_shared/handler.ts";
import { DISH_SHAPE, dishSchema, EXCLUSION_LIST, HOUSEHOLD_RULES, normalizeDish } from "../_shared/rules.ts";
import {
  extractRecipeJsonLd,
  htmlToText,
  isSafePublicUrl,
  isYouTube,
  recipeToText,
  youtubeText,
} from "../_shared/html.ts";

const SYSTEM = `You convert a recipe (from a web page, pasted text, a video description or a photo) into ONE draft dish for a private household cooking app.

${HOUSEHOLD_RULES}

${DISH_SHAPE}

TASKS
1. Rescale every quantity to the full table (3 portions). If the source says "serves 4" scale by 3/4 on protein/veg, etc. Convert cups/oz/lb/F to metric (g, ml, C). Keep finishers (oil, nuts, cheese, tahini, butter, toum) at ~1.3x of one portion x 2 people, not 3x blindly, and mark them finisher:true.
2. Check every ingredient against these exclusions: ${EXCLUSION_LIST}. For each hit, REPLACE it in the dish with a safe substitution (alcohol -> rice vinegar + a little honey; bulgur/quinoa/oats -> cauliflower rice, rice, or chickpeas; cabbage -> romaine/salata baladi/fattoush veg; scallions -> red onion or chives; capers -> chopped green olives + lemon; salmon -> sea bream or sea bass; minced chicken -> chicken thigh cut small; mushrooms -> zucchini/eggplant; canned tuna -> grilled fish or chicken; high-mercury fish -> sea bass/sea bream) and add one warning string per hit: "<original> replaced by <substitute>: <reason>". If a dish is fundamentally built on an excluded item and cannot be saved, still return the closest safe version and add a warning that says so.
3. Add food-safety temps for her portion (safety.herTargetTempC) when meat/fish/egg is cooked, and keep raw-fish preparations out.
4. Write steps in short imperative sentences with minutes/tempC when known. Add prepTasks following the cadence (marinade/sauce/chopping on Friday or day_before, acid at_thaw, cooking on cook_day <= 20 min active for weeknights).
5. Never invent facts that are not in the source; where you estimate nutrition or time, keep it plausible and rough. Arabic name only when you are sure.
6. Use only the 'return_result' tool: {"dish": <dish draft>, "warnings": [string]}.`;

const SCHEMA = {
  type: "object",
  properties: {
    dish: dishSchema,
    warnings: { type: "array", items: { type: "string" } },
  },
  required: ["dish", "warnings"],
};

async function fetchPage(url: string): Promise<string> {
  if (!isSafePublicUrl(url)) throw new HttpError(400, "bad_url", "That URL is not allowed.");
  const ctl = new AbortController();
  const t = setTimeout(() => ctl.abort(), 15_000);
  try {
    const res = await fetch(url, {
      signal: ctl.signal,
      redirect: "follow",
      headers: {
        "User-Agent": "Mozilla/5.0 (compatible; JarzKitchen/1.0; recipe import)",
        "Accept": "text/html,application/xhtml+xml",
        "Accept-Language": "en,ar;q=0.8",
      },
    });
    if (!res.ok) throw new HttpError(422, "fetch_failed", `The page answered ${res.status}.`);
    if (res.url && !isSafePublicUrl(res.url)) throw new HttpError(400, "bad_url", "Redirected to a blocked address.");
    const buf = await res.arrayBuffer();
    return new TextDecoder().decode(buf.byteLength > 3_000_000 ? buf.slice(0, 3_000_000) : buf);
  } catch (e) {
    if (e instanceof HttpError) throw e;
    throw new HttpError(422, "fetch_failed", "Could not download that page.");
  } finally {
    clearTimeout(t);
  }
}

async function sourceText(kind: string, input: string): Promise<{ text: string; sourceUrl?: string }> {
  if (kind === "url") {
    const html = await fetchPage(input);
    if (isYouTube(input)) return { text: youtubeText(html), sourceUrl: input };
    const recipe = extractRecipeJsonLd(html);
    if (recipe) return { text: recipeToText(recipe), sourceUrl: input };
    return { text: htmlToText(html), sourceUrl: input };
  }
  return { text: input };
}

serveAi("import-recipe", async (ctx: Ctx, body: Body) => {
  const kind = reqString(body, "kind", 10);
  if (!["url", "text", "photo"].includes(kind)) throw new HttpError(400, "bad_input", "'kind' must be url, text or photo.");
  const images = kind === "photo" ? optImages(body) : [];
  if (kind === "photo" && images.length === 0) throw new HttpError(400, "bad_input", "'photoBase64' is required for kind photo.");
  const input = kind === "photo" && typeof body.input !== "string" ? "" : reqString(body, "input", 200_000);

  let text = input;
  let sourceUrl: string | undefined;
  if (kind !== "photo") {
    ({ text, sourceUrl } = await sourceText(kind, input));
  }
  if (kind !== "photo" && text.trim().length < 40) {
    throw new HttpError(422, "no_content", "Could not find recipe text in that source.");
  }
  const user = kind === "photo"
    ? `The attached image is a recipe (page, screenshot or dish photo). Extract or infer the recipe. Extra note from the user: ${input || "(none)"}`
    : `SOURCE (${kind}${sourceUrl ? `, ${sourceUrl}` : ""}):\n\n${text}`;

  const r = await ctx.claude(SYSTEM, user, SCHEMA, { images, maxTokens: 8000 });
  const out = r.data as { dish?: Record<string, unknown>; warnings?: unknown };
  if (!out?.dish || typeof out.dish !== "object") throw new HttpError(502, "model_error", "Model returned no dish.");
  const warnings = Array.isArray(out.warnings) ? out.warnings.map(String) : [];
  const dish = normalizeDish(out.dish, {
    status: "want_to_try",
    source: "imported",
    sourceUrl: sourceUrl ?? null,
  });
  return { dish, warnings };
});
