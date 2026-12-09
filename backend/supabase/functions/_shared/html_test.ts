import { assert, assertEquals } from "jsr:@std/assert@1";
import { extractRecipeJsonLd, htmlToText, isSafePublicUrl, isYouTube, recipeToText, youtubeText } from "./html.ts";

const wrap = (j: unknown) => `<html><script type="application/ld+json">${JSON.stringify(j)}</script></html>`;

Deno.test("jsonld: plain object", () => {
  const r = extractRecipeJsonLd(wrap({ "@type": "Recipe", name: "A" }));
  assertEquals(r?.name, "A");
});

Deno.test("jsonld: @graph", () => {
  const r = extractRecipeJsonLd(wrap({ "@context": "x", "@graph": [{ "@type": "WebSite" }, { "@type": ["Recipe", "Thing"], name: "B" }] }));
  assertEquals(r?.name, "B");
});

Deno.test("jsonld: top-level array and malformed block skipped", () => {
  const html = `<script type="application/ld+json">{bad json</script>` + wrap([{ "@type": "Person" }, { "@type": "Recipe", name: "C" }]);
  assertEquals(extractRecipeJsonLd(html)?.name, "C");
});

Deno.test("jsonld: none", () => {
  assertEquals(extractRecipeJsonLd("<html>nothing</html>"), null);
});

Deno.test("recipeToText: HowToStep, HowToSection, entities", () => {
  const t = recipeToText({
    name: "Chicken &amp; rice",
    recipeIngredient: ["200 g chicken", "1 tsp salt"],
    recipeInstructions: [
      { "@type": "HowToSection", name: "Prep", itemListElement: [{ "@type": "HowToStep", text: "Cut" }] },
      { "@type": "HowToStep", text: "Cook" },
    ],
  });
  assert(t.includes("Title: Chicken & rice"));
  assert(t.includes("- 200 g chicken"));
  assert(t.includes("1. [Prep]"));
  assert(t.includes("3. Cook"));
});

Deno.test("htmlToText strips scripts and tags", () => {
  const t = htmlToText("<nav>menu</nav><script>x()</script><p>Hello <b>world</b></p><p>Two</p>");
  assertEquals(t, "Hello world\nTwo");
});

Deno.test("youtube", () => {
  assert(isYouTube("https://www.youtube.com/watch?v=abc"));
  assert(isYouTube("https://youtu.be/abc"));
  assert(!isYouTube("https://example.com/youtube.com"));
  const t = youtubeText('<title>Kebab - YouTube</title>..."shortDescription":"Line1\\nLine2 \\"q\\""..');
  assert(t.includes("Video title: Kebab"));
  assert(t.includes("Line1\nLine2 \"q\""));
});

Deno.test("isSafePublicUrl", () => {
  assert(isSafePublicUrl("https://example.com/r"));
  assert(!isSafePublicUrl("http://localhost:3000"));
  assert(!isSafePublicUrl("http://192.168.1.5/x"));
  assert(!isSafePublicUrl("http://169.254.169.254/latest"));
  assert(!isSafePublicUrl("file:///etc/passwd"));
});
