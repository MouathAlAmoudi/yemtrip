// Run: npx deno test --allow-env supabase/functions/_shared/errors_test.ts
// The client only gets a code + a generic Arabic text (F10 of docs/audits/security_report.md).
import { assert, assertEquals } from "jsr:@std/assert@1";
import { ErrorCode, errorCode, HTTP_STATUS, SAFE_MESSAGES, safeErrorBody } from "./errors.ts";
import { GeminiError } from "./gemini.ts";

Deno.test("errorCode: Gemini overload → busy, time limit → timeout, the rest → server", () => {
  assertEquals(errorCode(new GeminiError("x", 429)), "busy");
  assertEquals(errorCode(new GeminiError("x", 503)), "busy");
  assertEquals(errorCode(new GeminiError("x", 500)), "busy");
  assertEquals(errorCode(new GeminiError("Gemini did not answer in time (m): request time limit")), "timeout");
  assertEquals(errorCode(new GeminiError("bad", 400)), "server");
  assertEquals(errorCode(new Error("boom")), "server");
  assertEquals(errorCode("text"), "server");
});

Deno.test("safeErrorBody: code + safe text + extra, never the internal message", () => {
  const body: Record<string, unknown> = safeErrorBody("rate_limited", { retry_after_minutes: 12 });
  assertEquals(body, { ok: false, code: "rate_limited", error: SAFE_MESSAGES.rate_limited, retry_after_minutes: 12 });
  assert(!JSON.stringify(safeErrorBody("server")).includes("boom"));
});

Deno.test("every code has an Arabic message and an HTTP status", () => {
  const codes: ErrorCode[] = ["bad_request", "too_large", "auth", "rate_limited", "busy", "timeout", "server"];
  for (const c of codes) {
    assert(/[؀-ۿ]/.test(SAFE_MESSAGES[c]), c);
    assert(HTTP_STATUS[c] >= 400, c);
  }
  assertEquals(HTTP_STATUS.auth, 401);
  assertEquals(HTTP_STATUS.too_large, 413);
  assertEquals(HTTP_STATUS.rate_limited, 429);
});
