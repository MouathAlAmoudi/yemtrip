// Safe errors for the client (F10 of docs/audits/security_report.md).
// The client only ever gets a machine code + a short generic Arabic message.
// The details (Gemini status, table, …) stay in the server logs, which never
// contain the user's text, tokens or e-mail.

import { GeminiError } from "./gemini.ts";

export type ErrorCode =
  | "bad_request"
  | "too_large"
  | "auth"
  | "rate_limited"
  | "busy"
  | "timeout"
  | "server";

export const SAFE_MESSAGES: Record<ErrorCode, string> = {
  bad_request: "الطلب غير صالح.",
  too_large: "الطلب أكبر من المسموح.",
  auth: "يجب تسجيل الدخول أولًا.",
  rate_limited: "وصلت إلى الحد المسموح من الطلبات، حاول لاحقًا.",
  busy: "الخدمة مشغولة الآن، حاول بعد قليل.",
  timeout: "استغرق الرد وقتًا طويلًا، حاول مرة أخرى.",
  server: "حدث خطأ غير متوقع، حاول مرة أخرى.",
};

export const HTTP_STATUS: Record<ErrorCode, number> = {
  bad_request: 400,
  too_large: 413,
  auth: 401,
  rate_limited: 429,
  busy: 503,
  timeout: 504,
  server: 500,
};

/** Kind of an internal failure: Gemini overloaded / out of time / anything else. */
export function errorCode(e: unknown): "busy" | "timeout" | "server" {
  if (e instanceof GeminiError) {
    if (e.status === 429 || e.status === 500 || e.status === 503) return "busy";
    if (/did not answer in time|time limit/i.test(e.message)) return "timeout";
  }
  return "server";
}

/** The body sent to the client for an error (no internal detail). */
export function safeErrorBody(code: ErrorCode, extra: Record<string, unknown> = {}) {
  return { ok: false, code, error: SAFE_MESSAGES[code], ...extra };
}

/** Internal message for the logs only. */
export function logText(e: unknown): string {
  return e instanceof Error ? e.message : String(e);
}
