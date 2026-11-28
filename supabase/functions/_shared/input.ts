// Reads and caps everything the client sends to the agents function (F1 of
// docs/audits/security_report.md). Every user field is untrusted: it is cut to
// a fixed size here before any agent or the database sees it.

import type { ChatTurn, TripForm } from "./agents/orchestrator.ts";

export const MAX_BODY_BYTES = 32_000;
export const MAX_MESSAGE_CHARS = 2000;
export const MAX_HISTORY = 10;
export const MAX_TURN_CHARS = 600;
export const MAX_INTERESTS = 10;
export const MAX_INTEREST_CHARS = 40;
export const MAX_PLACE_IDS = 10;
export const MAX_ID_CHARS = 80;
export const MAX_CITY_CHARS = 60;

const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

/** Up to [max] trimmed, non-empty strings of at most [chars] characters. */
function strings(v: unknown, max: number, chars: number): string[] | undefined {
  if (!Array.isArray(v)) return undefined;
  const out: string[] = [];
  for (const x of v) {
    if (out.length >= max) break;
    if (typeof x !== "string") continue;
    const s = x.trim().slice(0, chars);
    if (s) out.push(s);
  }
  return out;
}

export function readForm(body: Record<string, unknown>): TripForm | undefined {
  const f = (typeof body.form === "object" && body.form ? body.form : {}) as Record<string, unknown>;
  const city = typeof f.city === "string" ? f.city.trim().slice(0, MAX_CITY_CHARS) : "";
  const date = f.start_date ?? body.start_date;
  const days = Number(f.days ?? body.days);
  const form: TripForm = {
    city: city || undefined,
    days: Number.isFinite(days) && days > 0 ? days : undefined,
    interests: strings(f.interests, MAX_INTERESTS, MAX_INTEREST_CHARS),
    start_date: typeof date === "string" && DATE_RE.test(date) ? date : undefined,
    place_ids: strings(f.place_ids, MAX_PLACE_IDS, MAX_ID_CHARS),
  };
  return Object.values(form).some((v) => v !== undefined) ? form : undefined;
}

/** Last chat messages sent by the app (for follow-up questions), cleaned and capped. */
export function readHistory(body: Record<string, unknown>): ChatTurn[] {
  if (!Array.isArray(body.history)) return [];
  const turns: ChatTurn[] = [];
  for (const h of body.history.slice(-MAX_HISTORY * 3)) {
    if (!h || typeof h !== "object") continue;
    const { role, text } = h as Record<string, unknown>;
    if ((role !== "user" && role !== "assistant") || typeof text !== "string" || !text.trim()) continue;
    turns.push({ role, text: text.trim().slice(0, MAX_TURN_CHARS) });
  }
  return turns.slice(-MAX_HISTORY);
}

export function readMessage(body: Record<string, unknown>): string {
  return typeof body.message === "string" ? body.message.trim().slice(0, MAX_MESSAGE_CHARS) : "";
}

/**
 * The JSON body, or an error code. Bodies over MAX_BODY_BYTES are refused
 * before parsing (Content-Length first, then the real size).
 */
export async function readBody(
  req: Request,
): Promise<{ body: Record<string, unknown> } | { error: "too_large" | "bad_request" }> {
  const declared = Number(req.headers.get("content-length"));
  if (Number.isFinite(declared) && declared > MAX_BODY_BYTES) return { error: "too_large" };
  const raw = new Uint8Array(await req.arrayBuffer());
  if (raw.byteLength > MAX_BODY_BYTES) return { error: "too_large" };
  try {
    const body = JSON.parse(new TextDecoder().decode(raw));
    return body && typeof body === "object" && !Array.isArray(body) ? { body } : { error: "bad_request" };
  } catch {
    return { error: "bad_request" };
  }
}
