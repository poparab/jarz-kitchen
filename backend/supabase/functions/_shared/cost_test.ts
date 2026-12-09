import { assertEquals } from "jsr:@std/assert@1";
import { capExceeded, estimateUsd, monthKey, pricesFromEnv } from "./cost.ts";

Deno.test("estimateUsd", () => {
  assertEquals(estimateUsd(1_000_000, 0, { inPerMTok: 3, outPerMTok: 15 }), 3);
  assertEquals(estimateUsd(2000, 1000, { inPerMTok: 3, outPerMTok: 15 }), 0.021);
  assertEquals(estimateUsd(0, 0, { inPerMTok: 3, outPerMTok: 15 }), 0);
});

Deno.test("pricesFromEnv", () => {
  const env: Record<string, string> = { CLAUDE_PRICE_IN_PER_MTOK: "3", CLAUDE_PRICE_OUT_PER_MTOK: "15" };
  assertEquals(pricesFromEnv("CLAUDE", (k) => env[k]), { inPerMTok: 3, outPerMTok: 15 });
  assertEquals(pricesFromEnv("GEMINI", (k) => env[k]), null);
});

Deno.test("monthKey and cap", () => {
  assertEquals(monthKey(new Date("2026-12-08T10:00:00Z")), "2026-12");
  assertEquals(capExceeded(10, 10), true);
  assertEquals(capExceeded(9.99, 10), false);
});
