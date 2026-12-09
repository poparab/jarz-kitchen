// Pure cost helpers. Prices (USD per million tokens) come from env, never hard-coded.

export interface Prices {
  inPerMTok: number;
  outPerMTok: number;
}

export function estimateUsd(inputTokens: number, outputTokens: number, p: Prices): number {
  const usd = (inputTokens * p.inPerMTok + outputTokens * p.outPerMTok) / 1_000_000;
  return Math.round(usd * 1_000_000) / 1_000_000;
}

/** Reads `<PREFIX>_PRICE_IN_PER_MTOK` / `<PREFIX>_PRICE_OUT_PER_MTOK` (PREFIX = CLAUDE | GEMINI). */
export function pricesFromEnv(prefix: string, get: (k: string) => string | undefined): Prices | null {
  const i = Number(get(`${prefix}_PRICE_IN_PER_MTOK`));
  const o = Number(get(`${prefix}_PRICE_OUT_PER_MTOK`));
  if (!Number.isFinite(i) || !Number.isFinite(o) || get(`${prefix}_PRICE_IN_PER_MTOK`) === undefined ||
    get(`${prefix}_PRICE_OUT_PER_MTOK`) === undefined) return null;
  return { inPerMTok: i, outPerMTok: o };
}

export function monthKey(d = new Date()): string {
  return d.toISOString().slice(0, 7);
}

export function capExceeded(spentUsd: number, capUsd: number): boolean {
  return spentUsd >= capUsd;
}
