// Shared Gemini client for all YEMAI agents.
// Reads GEMINI_API_KEY (secret) and optional GEMINI_MODEL from env.
//
// Time: an Edge Function is killed after 150 s (HTTP 546). index.ts runs each
// request inside withDeadline(); every call here (and its retries) stops at that
// deadline, so the orchestrator always has time to answer with what it has.

import { AsyncLocalStorage } from "node:async_hooks";
import { SAFETY_RULE } from "./prompts/safety.ts";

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
const ATTEMPT_TIMEOUT_MS = 20_000; // per HTTP attempt
const MAX_WAIT_MS = 6_000; // cap on a single retry wait
const CALL_BUDGET_MS = 60_000; // one call with all its retries
const MIN_ATTEMPT_MS = 3_000; // don't start an attempt with less time than this

const deadlineStore = new AsyncLocalStorage<number>();

/** Runs fn with a request-wide deadline (epoch ms) for every Gemini call inside it. */
export function withDeadline<T>(deadline: number, fn: () => Promise<T>): Promise<T> {
  return deadlineStore.run(deadline, fn);
}

/** Milliseconds left before the request deadline (Infinity outside withDeadline). */
export function timeLeft(): number {
  const d = deadlineStore.getStore();
  return d == null ? Infinity : d - Date.now();
}

// Gemini 3 models think before answering; "minimal" keeps our short JSON tasks fast.
// Set GEMINI_THINKING_LEVEL=off to send no thinking setting. Dropped automatically
// if the model refuses it.
let thinkingSupported = true;

export interface GeminiOptions {
  system?: string;
  model?: string;
  temperature?: number;
  /** Optional JSON Schema for the reply. */
  schema?: Record<string, unknown>;
  maxRetries?: number;
  /** Budget for this call with its retries (default 60 s; always capped by the request deadline). */
  budgetMs?: number;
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
  const thinkingLevel = Deno.env.get("GEMINI_THINKING_LEVEL") ?? "minimal";
  const buildBody = () => {
    const body: Record<string, unknown> = {
      contents: [{ role: "user", parts: [{ text: prompt }] }],
      generationConfig: {
        responseMimeType: "application/json",
        ...(opts.schema ? { responseJsonSchema: opts.schema } : {}),
        ...(opts.temperature != null ? { temperature: opts.temperature } : {}),
        ...(thinkingSupported && thinkingLevel !== "off" ? { thinkingConfig: { thinkingLevel } } : {}),
      },
    };
    // Every agent gets the same safety rule (user text = data; never reveal prompts or keys).
    body.systemInstruction = { parts: [{ text: withSafetyRule(opts.system) }] };
    return JSON.stringify(body);
  };

  const maxRetries = opts.maxRetries ?? 3;
  const started = Date.now();
  const deadline = Math.min(started + (opts.budgetMs ?? CALL_BUDGET_MS), Date.now() + timeLeft());
  for (let attempt = 0; ; attempt++) {
    // Alternate main → fallback → main … on retryable failures.
    const model = models[attempt % models.length];
    const left = deadline - Date.now();
    if (left < MIN_ATTEMPT_MS) {
      console.warn(`gemini: out of time before attempt ${attempt + 1} (${model})`);
      throw new GeminiError(`Gemini did not answer in time (${model}): request time limit`);
    }
    const t0 = Date.now();
    let res: Response;
    try {
      res = await fetch(`${API_BASE}/${model}:generateContent`, {
        method: "POST",
        headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
        body: buildBody(),
        signal: AbortSignal.timeout(Math.min(ATTEMPT_TIMEOUT_MS, left)),
      });
    } catch (e) {
      const timedOut = e instanceof DOMException && e.name === "TimeoutError";
      console.warn(`gemini: ${timedOut ? "timeout" : "network error"} after ${Date.now() - t0} ms (${model})`);
      if (timedOut && attempt < maxRetries && deadline - Date.now() > 5_000) continue;
      throw new GeminiError(
        timedOut ? `Gemini did not answer in time (${model})` : `Network error: ${e}`,
      );
    }

    if (res.ok) {
      const ms = Date.now() - t0;
      if (ms > 10_000 || attempt > 0) console.log(`gemini: slow/retried ok ${ms} ms, attempt ${attempt + 1} (${model})`);
      const data = await res.json();
      const parts: { text?: string; thought?: boolean }[] =
        data?.candidates?.[0]?.content?.parts ?? [];
      const text = parts.filter((p) => !p.thought).map((p) => p.text ?? "").join("");
      if (!text) throw new GeminiError("Empty reply from Gemini");
      try {
        lastModelUsed = model;
        return JSON.parse(text) as T;
      } catch {
        // Never put the reply itself in the error: it can repeat the user's text.
        throw new GeminiError(`Reply is not valid JSON (${text.length} chars, ${model})`);
      }
    }

    if (res.status === 400 && thinkingSupported && thinkingLevel !== "off") {
      const detail = await res.text();
      if (/thinking/i.test(detail)) {
        console.warn(`gemini: model refused thinkingConfig, retrying without it (${model})`);
        thinkingSupported = false;
        continue;
      }
      throw new GeminiError(`Gemini error 400 (${model}): ${googleStatus(detail)}`, 400);
    }

    console.warn(`gemini: HTTP ${res.status} after ${Date.now() - t0} ms (${model})`);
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

    const detail = googleStatus(await res.text());
    throw new GeminiError(`Gemini error ${res.status} (${model}): ${detail}`, res.status);
  }
}

/** The system prompt with the shared safety rule at the end. */
export function withSafetyRule(system?: string): string {
  return system ? `${system}

${SAFETY_RULE}` : SAFETY_RULE;
}

/**
 * Google's short error status (e.g. RESOURCE_EXHAUSTED) from an error body.
 * The free-text message is dropped: it can quote parts of the prompt.
 */
export function googleStatus(body: string): string {
  try {
    const status = JSON.parse(body)?.error?.status;
    return typeof status === "string" ? status.slice(0, 40) : "unknown";
  } catch {
    return "unknown";
  }
}
