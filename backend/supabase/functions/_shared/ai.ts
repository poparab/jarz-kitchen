import { HttpError } from "./cors.ts";
import { estimateUsd, pricesFromEnv } from "./cost.ts";

export interface AiImage {
  mediaType: string; // image/jpeg | image/png | image/webp
  base64: string;
}

export interface AiResult<T = unknown> {
  data: T; // parsed JSON when a schema was given, else the text
  text: string;
  inputTokens: number;
  outputTokens: number;
  usd: number;
  model: string;
}

export interface AiOptions {
  images?: AiImage[];
  maxTokens?: number;
  temperature?: number;
}

const env = (k: string) => Deno.env.get(k);

function requirePrices(prefix: string) {
  const p = pricesFromEnv(prefix, env);
  if (!p) {
    throw new HttpError(
      500,
      "prices_missing",
      `Set ${prefix}_PRICE_IN_PER_MTOK and ${prefix}_PRICE_OUT_PER_MTOK secrets (USD per million tokens).`,
    );
  }
  return p;
}

/**
 * Calls the Anthropic Messages API. With `jsonSchema` the model is forced to answer through a
 * tool call whose input_schema is the schema, so `data` is always a parsed object.
 */
export async function callClaude(
  system: string,
  user: string,
  jsonSchema?: Record<string, unknown>,
  opts: AiOptions = {},
): Promise<AiResult> {
  const key = env("ANTHROPIC_API_KEY");
  if (!key) throw new HttpError(500, "no_api_key", "ANTHROPIC_API_KEY secret is not set.");
  const prices = requirePrices("CLAUDE");
  const model = env("CLAUDE_MODEL") || "claude-sonnet-5-5";

  const content: unknown[] = [];
  for (const im of opts.images ?? []) {
    content.push({ type: "image", source: { type: "base64", media_type: im.mediaType, data: im.base64 } });
  }
  content.push({ type: "text", text: user });

  const body: Record<string, unknown> = {
    model,
    max_tokens: opts.maxTokens ?? 8000,
    system,
    messages: [{ role: "user", content }],
  };
  if (opts.temperature !== undefined) body.temperature = opts.temperature;
  if (jsonSchema) {
    body.tools = [{
      name: "return_result",
      description: "Return the final structured result.",
      input_schema: jsonSchema,
    }];
    body.tool_choice = { type: "tool", name: "return_result" };
  }

  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: { "x-api-key": key, "anthropic-version": "2023-06-01", "content-type": "application/json" },
    body: JSON.stringify(body),
  });
  const raw = await res.text();
  if (!res.ok) throw new HttpError(502, "model_error", `Claude API ${res.status}: ${raw.slice(0, 500)}`);
  const j = JSON.parse(raw);
  const inputTokens = j.usage?.input_tokens ?? 0;
  const outputTokens = j.usage?.output_tokens ?? 0;
  const blocks: Array<Record<string, unknown>> = j.content ?? [];
  const text = blocks.filter((b) => b.type === "text").map((b) => String(b.text)).join("\n");
  let data: unknown = text;
  if (jsonSchema) {
    const tu = blocks.find((b) => b.type === "tool_use");
    if (!tu) throw new HttpError(502, "model_error", "Model returned no structured result.");
    data = tu.input;
  }
  return { data, text, inputTokens, outputTokens, usd: estimateUsd(inputTokens, outputTokens, prices), model };
}

/** Optional Gemini fallback (text/JSON only). Needs GEMINI_API_KEY; model from GEMINI_MODEL. */
export async function callGemini(
  system: string,
  user: string,
  wantJson = false,
  opts: AiOptions = {},
): Promise<AiResult> {
  const key = env("GEMINI_API_KEY");
  if (!key) throw new HttpError(500, "no_api_key", "GEMINI_API_KEY secret is not set.");
  const prices = requirePrices("GEMINI");
  const model = env("GEMINI_MODEL") || "gemini-2.5-flash";
  const parts: unknown[] = (opts.images ?? []).map((im) => ({ inline_data: { mime_type: im.mediaType, data: im.base64 } }));
  parts.push({ text: user });
  const body: Record<string, unknown> = {
    systemInstruction: { parts: [{ text: system }] },
    contents: [{ role: "user", parts }],
    generationConfig: {
      maxOutputTokens: opts.maxTokens ?? 8000,
      ...(wantJson ? { responseMimeType: "application/json" } : {}),
    },
  };
  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`,
    { method: "POST", headers: { "x-goog-api-key": key, "content-type": "application/json" }, body: JSON.stringify(body) },
  );
  const raw = await res.text();
  if (!res.ok) throw new HttpError(502, "model_error", `Gemini API ${res.status}: ${raw.slice(0, 500)}`);
  const j = JSON.parse(raw);
  const text: string = (j.candidates?.[0]?.content?.parts ?? []).map((p: { text?: string }) => p.text ?? "").join("");
  const inputTokens = j.usageMetadata?.promptTokenCount ?? 0;
  const outputTokens = (j.usageMetadata?.candidatesTokenCount ?? 0) + (j.usageMetadata?.thoughtsTokenCount ?? 0);
  let data: unknown = text;
  if (wantJson) {
    try {
      data = JSON.parse(text);
    } catch {
      throw new HttpError(502, "model_error", "Gemini returned invalid JSON.");
    }
  }
  return { data, text, inputTokens, outputTokens, usd: estimateUsd(inputTokens, outputTokens, prices), model };
}
