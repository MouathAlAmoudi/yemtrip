// Run: npx deno test --allow-env supabase/functions/_shared/input_test.ts
// Caps on everything the client sends (F1 of docs/audits/security_report.md).
import { assertEquals } from "jsr:@std/assert@1";
import {
  MAX_BODY_BYTES,
  MAX_CITY_CHARS,
  MAX_HISTORY,
  MAX_ID_CHARS,
  MAX_INTEREST_CHARS,
  MAX_INTERESTS,
  MAX_MESSAGE_CHARS,
  MAX_PLACE_IDS,
  MAX_TURN_CHARS,
  readBody,
  readForm,
  readHistory,
  readMessage,
} from "./input.ts";

const post = (body: string, headers: Record<string, string> = {}) =>
  new Request("http://x/agents", { method: "POST", body, headers });

Deno.test("readBody: JSON object ok; bad JSON, arrays and too big bodies refused", async () => {
  assertEquals(await readBody(post('{"message":"hi"}')), { body: { message: "hi" } });
  assertEquals(await readBody(post("not json")), { error: "bad_request" });
  assertEquals(await readBody(post("[1,2]")), { error: "bad_request" });
  assertEquals(await readBody(post("null")), { error: "bad_request" });
  const big = JSON.stringify({ message: "a".repeat(MAX_BODY_BYTES) });
  assertEquals(await readBody(post(big)), { error: "too_large" });
  // A declared Content-Length over the limit is refused before reading.
  assertEquals(await readBody(post("{}", { "content-length": String(MAX_BODY_BYTES + 1) })), { error: "too_large" });
});

Deno.test("readMessage: trimmed, capped, non-strings → empty", () => {
  assertEquals(readMessage({ message: "  مرحبا  " }), "مرحبا");
  assertEquals(readMessage({ message: "a".repeat(MAX_MESSAGE_CHARS + 50) }).length, MAX_MESSAGE_CHARS);
  assertEquals(readMessage({ message: 42 }), "");
  assertEquals(readMessage({}), "");
});

Deno.test("readHistory: only user/assistant text turns, last MAX_HISTORY, each capped", () => {
  const turns = Array.from({ length: 15 }, (_, i) => ({ role: i % 2 ? "assistant" : "user", text: `t${i}` }));
  const out = readHistory({ history: turns });
  assertEquals(out.length, MAX_HISTORY);
  assertEquals(out.at(-1)?.text, "t14");
  assertEquals(
    readHistory({ history: [{ role: "system", text: "x" }, { role: "user", text: "  " }, { role: "user", text: 5 }, null] }),
    [],
  );
  assertEquals(readHistory({ history: [{ role: "user", text: "a".repeat(MAX_TURN_CHARS + 10) }] })[0].text.length, MAX_TURN_CHARS);
  assertEquals(readHistory({ history: "nope" }), []);
});

Deno.test("readForm: caps lists and strings, checks the date, nothing → undefined", () => {
  assertEquals(readForm({}), undefined);
  assertEquals(readForm({ form: { days: 0, start_date: "tomorrow" } }), undefined);
  const f = readForm({
    form: {
      city: "c".repeat(MAX_CITY_CHARS + 5),
      days: "3",
      interests: [...Array(MAX_INTERESTS + 3).fill("i".repeat(MAX_INTEREST_CHARS + 5)), 7],
      place_ids: Array(MAX_PLACE_IDS + 2).fill("p".repeat(MAX_ID_CHARS + 5)),
      start_date: "2026-12-01",
    },
  })!;
  assertEquals(f.city!.length, MAX_CITY_CHARS);
  assertEquals(f.days, 3);
  assertEquals(f.interests!.length, MAX_INTERESTS);
  assertEquals(f.interests![0].length, MAX_INTEREST_CHARS);
  assertEquals(f.place_ids!.length, MAX_PLACE_IDS);
  assertEquals(f.place_ids![0].length, MAX_ID_CHARS);
  assertEquals(f.start_date, "2026-12-01");
  assertEquals(readForm({ form: { days: 2, start_date: "2026-12-01'; drop" } })?.start_date, undefined);
});
