// Pure HTML helpers: JSON-LD Recipe extraction, HTML -> text, YouTube description, SSRF guard.

export function isYouTube(url: string): boolean {
  try {
    const h = new URL(url).hostname.replace(/^www\./, "").replace(/^m\./, "");
    return h === "youtube.com" || h === "youtu.be" || h === "music.youtube.com";
  } catch {
    return false;
  }
}

/** Rejects non-http(s) and obviously private/loopback hosts (basic SSRF guard). */
export function isSafePublicUrl(url: string): boolean {
  let u: URL;
  try {
    u = new URL(url);
  } catch {
    return false;
  }
  if (u.protocol !== "http:" && u.protocol !== "https:") return false;
  const h = u.hostname.toLowerCase();
  if (h === "localhost" || h.endsWith(".localhost") || h.endsWith(".local") || h.endsWith(".internal")) return false;
  if (h.startsWith("[") || h.includes(":")) return false; // IPv6 literals
  const m = h.match(/^(\d+)\.(\d+)\.(\d+)\.(\d+)$/);
  if (m) {
    const [a, b] = [Number(m[1]), Number(m[2])];
    if (a === 10 || a === 127 || a === 0 || (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) ||
      (a === 192 && b === 168)) return false;
  }
  return true;
}

function typeIncludes(node: Record<string, unknown>, t: string): boolean {
  const ty = node["@type"];
  if (typeof ty === "string") return ty === t;
  return Array.isArray(ty) && ty.includes(t);
}

function walk(node: unknown, out: Record<string, unknown>[]) {
  if (Array.isArray(node)) {
    for (const n of node) walk(n, out);
  } else if (node && typeof node === "object") {
    const o = node as Record<string, unknown>;
    if (typeIncludes(o, "Recipe")) out.push(o);
    if (o["@graph"]) walk(o["@graph"], out);
  }
}

/** Returns the first schema.org Recipe found in any ld+json script (handles arrays and @graph). */
export function extractRecipeJsonLd(html: string): Record<string, unknown> | null {
  const re = /<script[^>]+type\s*=\s*["']application\/ld\+json["'][^>]*>([\s\S]*?)<\/script>/gi;
  let m: RegExpExecArray | null;
  while ((m = re.exec(html)) !== null) {
    const raw = m[1].trim().replace(/^<!--/, "").replace(/-->$/, "");
    try {
      const found: Record<string, unknown>[] = [];
      walk(JSON.parse(raw), found);
      if (found.length) return found[0];
    } catch {
      // ignore malformed block, try next
    }
  }
  return null;
}

function asText(v: unknown): string {
  if (v == null) return "";
  if (typeof v === "string") return decodeEntities(v).trim();
  if (typeof v === "number") return String(v);
  if (Array.isArray(v)) return v.map(asText).filter(Boolean).join(", ");
  if (typeof v === "object") {
    const o = v as Record<string, unknown>;
    return asText(o.text ?? o.name ?? "");
  }
  return "";
}

function instructionLines(v: unknown): string[] {
  if (v == null) return [];
  if (typeof v === "string") {
    return stripTags(v).split(/\r?\n+/).map((s) => s.trim()).filter(Boolean);
  }
  if (Array.isArray(v)) return v.flatMap(instructionLines);
  if (typeof v === "object") {
    const o = v as Record<string, unknown>;
    if (o.itemListElement) {
      const head = typeof o.name === "string" && typeof o["@type"] === "string" && o["@type"] === "HowToSection"
        ? [`[${o.name}]`]
        : [];
      return [...head, ...instructionLines(o.itemListElement)];
    }
    const t = asText(o.text ?? o.name);
    return t ? [t] : [];
  }
  return [];
}

/** Compact plain-text rendering of a schema.org Recipe node for the model. */
export function recipeToText(r: Record<string, unknown>): string {
  const lines: string[] = [];
  lines.push(`Title: ${asText(r.name)}`);
  if (r.description) lines.push(`Description: ${asText(r.description)}`);
  if (r.recipeYield) lines.push(`Yield: ${asText(r.recipeYield)}`);
  if (r.prepTime) lines.push(`Prep time: ${asText(r.prepTime)}`);
  if (r.cookTime) lines.push(`Cook time: ${asText(r.cookTime)}`);
  if (r.totalTime) lines.push(`Total time: ${asText(r.totalTime)}`);
  if (r.recipeCuisine) lines.push(`Cuisine: ${asText(r.recipeCuisine)}`);
  const ing = Array.isArray(r.recipeIngredient) ? r.recipeIngredient : [];
  if (ing.length) lines.push("Ingredients:", ...ing.map((i) => `- ${asText(i)}`));
  const steps = instructionLines(r.recipeInstructions);
  if (steps.length) lines.push("Instructions:", ...steps.map((s, i) => `${i + 1}. ${s}`));
  return lines.join("\n");
}

export function decodeEntities(s: string): string {
  return s
    .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
    .replace(/&quot;/g, '"').replace(/&#39;|&apos;/g, "'").replace(/&nbsp;/g, " ")
    .replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(Number(n)))
    .replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16)));
}

export function stripTags(s: string): string {
  return decodeEntities(s.replace(/<br\s*\/?>/gi, "\n").replace(/<\/(p|div|li|h\d|tr)>/gi, "\n").replace(/<[^>]+>/g, ""));
}

/** Strips scripts/styles/nav and tags; collapses whitespace; truncates. */
export function htmlToText(html: string, maxChars = 30_000): string {
  const body = html
    .replace(/<script[\s\S]*?<\/script>/gi, " ")
    .replace(/<style[\s\S]*?<\/style>/gi, " ")
    .replace(/<noscript[\s\S]*?<\/noscript>/gi, " ")
    .replace(/<(nav|header|footer|aside|form|svg)[\s\S]*?<\/\1>/gi, " ")
    .replace(/<!--[\s\S]*?-->/g, " ");
  const text = stripTags(body).replace(/[ \t\f\v]+/g, " ").replace(/\n\s*\n+/g, "\n").trim();
  return text.length > maxChars ? text.slice(0, maxChars) : text;
}

/** Title + description of a YouTube watch page (from ytInitialPlayerResponse, else og tags). */
export function youtubeText(html: string): string {
  let title = "";
  let desc = "";
  const m = html.match(/"shortDescription":"((?:[^"\\]|\\.)*)"/);
  if (m) {
    try {
      desc = JSON.parse(`"${m[1]}"`);
    } catch {
      desc = m[1].replace(/\\n/g, "\n");
    }
  }
  const t = html.match(/<meta\s+name="title"\s+content="([^"]*)"/i) ?? html.match(/<title>([^<]*)<\/title>/i);
  if (t) title = decodeEntities(t[1]).replace(/ - YouTube$/, "");
  if (!desc) {
    const og = html.match(/<meta\s+(?:property="og:description"|name="description")\s+content="([^"]*)"/i);
    if (og) desc = decodeEntities(og[1]);
  }
  return `Video title: ${title}\nVideo description:\n${desc}`.trim();
}
