// Saves results for a signed-in user, with the user's own token (RLS: owner only).
// A failure here never breaks the answer; it is returned in `saved.error`.

import type { TraceStep } from "./trace.ts";

export interface SaveResult {
  user: boolean;
  trip_id: string | null;
  chat: boolean;
  error?: string;
}

function env() {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_ANON_KEY");
  if (!url || !key) throw new Error("SUPABASE_URL / SUPABASE_ANON_KEY missing");
  return { url, key };
}

/** The signed-in user's id, or null for the anon key / an invalid token. */
export async function userFromAuth(authHeader: string | null): Promise<string | null> {
  if (!authHeader?.startsWith("Bearer ")) return null;
  const { url, key } = env();
  if (authHeader.slice(7) === key) return null;
  const res = await fetch(`${url}/auth/v1/user`, { headers: { apikey: key, Authorization: authHeader } });
  if (!res.ok) {
    await res.body?.cancel();
    return null;
  }
  const user = await res.json();
  return typeof user?.id === "string" ? user.id : null;
}

async function insert<T>(table: string, authHeader: string, rows: unknown): Promise<T[]> {
  const { url, key } = env();
  const res = await fetch(`${url}/rest/v1/${table}?select=id`, {
    method: "POST",
    headers: {
      apikey: key,
      Authorization: authHeader,
      "Content-Type": "application/json",
      Prefer: "return=representation",
    },
    body: JSON.stringify(rows),
  });
  if (!res.ok) throw new Error(`${table}: HTTP ${res.status} ${await errorCodeOf(res)}`);
  return await res.json();
}

/** PostgREST's short error code (e.g. 23514) — never the body, which can echo row values. */
async function errorCodeOf(res: Response): Promise<string> {
  try {
    const j = await res.json();
    return typeof j?.code === "string" ? j.code.slice(0, 16) : "";
  } catch {
    return "";
  }
}

export async function saveResults(opts: {
  authHeader: string;
  saveChat: boolean;
  userMessage: string;
  answer: string;
  /** Saved to trips only when there is a plan. */
  trip: { request: unknown; plan: unknown; trace: TraceStep[] } | null;
}): Promise<SaveResult> {
  const out: SaveResult = { user: true, trip_id: null, chat: false };
  const errors: string[] = [];
  await Promise.all([
    opts.trip
      ? insert<{ id: string }>("trips", opts.authHeader, {
        request: opts.trip.request,
        plan_json: opts.trip.plan,
        agent_trace_json: opts.trip.trace,
      }).then((rows) => (out.trip_id = rows[0]?.id ?? null)).catch((e) => errors.push(String(e)))
      : Promise.resolve(),
    opts.saveChat
      ? insert("chat_messages", opts.authHeader, [
        { role: "user", content: opts.userMessage },
        { role: "assistant", content: opts.answer },
      ]).then(() => (out.chat = true)).catch((e) => errors.push(String(e)))
      : Promise.resolve(),
  ]);
  if (errors.length) {
    // Details only in the logs; the client gets a fixed code.
    console.error(`save: ${errors.join("; ")}`);
    out.error = "save_failed";
  }
  return out;
}

export interface Quota {
  allowed: boolean;
  used: number;
  max_per_hour: number;
  retry_after_minutes: number;
}

/**
 * Per-user limit (SQL function agent_use_quota: 20 requests / hour), called
 * with the user's token. Counts this request when allowed. Returns null when
 * the check itself fails (e.g. the database is unreachable): the caller then
 * refuses the request (fail closed), so the limit can never be skipped.
 */
export async function useQuota(authHeader: string): Promise<Quota | null> {
  const { url, key } = env();
  try {
    const res = await fetch(`${url}/rest/v1/rpc/agent_use_quota`, {
      method: "POST",
      headers: { apikey: key, Authorization: authHeader, "Content-Type": "application/json" },
      body: "{}",
    });
    if (!res.ok) throw new Error(`agent_use_quota: HTTP ${res.status} ${await errorCodeOf(res)}`);
    const rows = await res.json();
    const q = Array.isArray(rows) ? rows[0] : rows;
    return q && typeof q.allowed === "boolean" ? q as Quota : null;
  } catch (e) {
    console.error(`quota check failed, request refused: ${e instanceof Error ? e.message : e}`);
    return null;
  }
}
