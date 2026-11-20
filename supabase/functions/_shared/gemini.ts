// Shared Gemini client for all YEMAI agents.
// Reads GEMINI_API_KEY (secret) and optional GEMINI_MODEL from env.

// Default for now: Flash-Lite, because gemini-flash-latest hits quota (429)
// with our key. To switch later: secrets GEMINI_MODEL=gemini-flash-latest and
// GEMINI_FALLBACK_MODEL=gemini-3.5-flash-lite.
export const FLASH_LITE_MODEL = "gemini-3.5-flash-lite";
export const FLASH_MODEL = "gemini-flash-latest";
export const DEFAULT_MODEL = FLASH_LITE_MODEL;
// No separate fallback by default (same model = retries only).
export const FALLBACK_MODEL = DEFAULT_MODEL;

const API_BASE = "https://generativelanguage.googleapis.com/v1beta/models";
const RETRY_STATUSES = new Set([429, 500, 503]);
const ATTEMPT_TIMEOUT_MS = 25_000; // per request
const MAX_WAIT_MS = 8_000; // cap on a single retry wait
const TOTAL_BUDGET_MS = 110_000; // stay under the 150s Edge Function limit

export interface GeminiOptions {
  system?: string;
  model?: string;
  temperature?: number;
  /** Optional JSON Schema for the reply. */
  schema?: Record<string, unknown>;
  maxRetries?: number;
}

/** Model that produced the last successful reply (for the trace). */
export let lastModelUsed = "";

export class GeminiError extends Error {
  constructor(message: string, readonly status?: number) {
    super(message);
  }
}

/** Sends a prompt to Gemini and returns the reply parsed as JSON. */
export async function callGeminiJson<T = unknown>(
  prompt: string,
  opts: GeminiOptions = {},
): Promise<T> {
  const apiKey = Deno.env.get("GEMINI_API_KEY");
  if (!apiKey) throw new GeminiError("GEMINI_API_KEY is not set");

  const primary = opts.model ?? Deno.env.get("GEMINI_MODEL") ?? DEFAULT_MODEL;
  const fallback = Deno.env.get("GEMINI_FALLBACK_MODEL") ?? FALLBACK_MODEL;
  const models = primary === fallback ? [primary] : [primary, fallback];
  const body: Record<string, unknown> = {
    contents: [{ role: "user", parts: [{ text: prompt }] }],
    generationConfig: {
      responseMimeType: "application/json",
      ...(opts.schema ? { responseJsonSchema: opts.schema } : {}),
      ...(opts.temperature != null ? { temperature: opts.temperature } : {}),
    },
  };
  if (opts.system) {
    body.systemInstruction = { parts: [{ text: opts.system }] };
  }

  const maxRetries = opts.maxRetries ?? 4;
  const deadline = Date.now() + TOTAL_BUDGET_MS;
  for (let attempt = 0; ; attempt++) {
    // Alternate main → fallback → main … on retryable failures.
    const model = models[attempt % models.length];
    let res: Response;
    try {
      res = await fetch(`${API_BASE}/${model}:generateContent`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
        body: JSON.stringify(body),
        signal: AbortSignal.timeout(Math.min(ATTEMPT_TIMEOUT_MS, deadline - Date.now())),
      });
    } catch (e) {
      const timedOut = e instanceof DOMException && e.name === "TimeoutError";
      if (timedOut && attempt < maxRetries && deadline - Date.now() > 5_000) continue;
      throw new GeminiError(
        timedOut ? `Gemini did not answer in time (${model})` : `Network error: ${e}`,
      );
    }

    if (res.ok) {
      const data = await res.json();
      const parts: { text?: string; thought?: boolean }[] =
        data?.candidates?.[0]?.content?.parts ?? [];
      const text = parts.filter((p) => !p.thought).map((p) => p.text ?? "").join("");
      if (!text) throw new GeminiError("Empty reply from Gemini");
      try {
        lastModelUsed = model;
        return JSON.parse(text) as T;
      } catch {
        throw new GeminiError(`Reply is not valid JSON: ${text.slice(0, 200)}`);
      }
    }

    if (RETRY_STATUSES.has(res.status) && attempt < maxRetries) {
      const retryAfter = Number(res.headers.get("retry-after"));
      const waitMs = Math.min(
        MAX_WAIT_MS,
        retryAfter > 0 ? retryAfter * 1000 : 1000 * 2 ** attempt + Math.random() * 500,
      );
      if (Date.now() + waitMs + 5_000 < deadline) {
        await res.body?.cancel();
        // Switching model right away needs no wait.
        if (models.length === 1 || attempt % models.length === models.length - 1) {
          await new Promise((r) => setTimeout(r, waitMs));
        }
        continue;
      }
    }

    const detail = (await res.text()).slice(0, 300);
    throw new GeminiError(`Gemini error ${res.status} (${model}): ${detail}`, res.status);
  }
}
