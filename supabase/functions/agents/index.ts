// YEMAI — single entry point for all agents.
// The Orchestrator (agent 1) routes the message, runs only the agents it needs
// (Discovery, Expert, Trip Planner ⇄ Visit Preparation) and composes one answer.
// For a signed-in user: chat messages → chat_messages, a finished plan + trace → trips.
//
// POST { message, lang?, history?: [{role: "user"|"assistant", text}] (last 10),
//        form?: {city, days, interests[], start_date, place_ids[]}, save_chat?: boolean }
// Old fields still work: days, start_date (= form).

import { lastModelUsed, withDeadline } from "../_shared/gemini.ts";
import { Trace } from "../_shared/trace.ts";
import { loadCatalog } from "../_shared/catalog.ts";
import { detectLang, Lang } from "../_shared/lang.ts";
import { ChatTurn, runOrchestrator, TripForm } from "../_shared/agents/orchestrator.ts";
import { saveResults, useQuota, userFromAuth } from "../_shared/save.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });
}

function readForm(body: Record<string, unknown>): TripForm | undefined {
  const f = (typeof body.form === "object" && body.form ? body.form : {}) as Record<string, unknown>;
  const form: TripForm = {
    city: typeof f.city === "string" ? f.city : undefined,
    days: Number(f.days ?? body.days) || undefined,
    interests: Array.isArray(f.interests) ? f.interests.filter((x) => typeof x === "string") : undefined,
    start_date: typeof (f.start_date ?? body.start_date) === "string"
      ? String(f.start_date ?? body.start_date)
      : undefined,
    place_ids: Array.isArray(f.place_ids) ? f.place_ids.filter((x) => typeof x === "string") : undefined,
  };
  return Object.values(form).some((v) => v !== undefined) ? form : undefined;
}

// Time: the platform kills a worker 150 s after it boots (HTTP 546). Every Gemini
// call stops at this deadline, so the answer (with the best plan so far) is
// always sent before that. The app waits longer than this (170 s).
const BOOTED_AT = Date.now();
const REQUEST_BUDGET_MS = 120_000;
const WORKER_LIMIT_MS = 140_000; // 150 s minus room to save and reply
const MIN_BUDGET_MS = 45_000;

function requestDeadline(start: number): number {
  const byWorker = BOOTED_AT + WORKER_LIMIT_MS;
  return Math.min(start + REQUEST_BUDGET_MS, Math.max(byWorker, start + MIN_BUDGET_MS));
}

const MAX_HISTORY = 10;
const MAX_TURN_CHARS = 600;
const MAX_MESSAGE_CHARS = 2000;

/** Last chat messages sent by the app (for follow-up questions), cleaned and capped. */
function readHistory(body: Record<string, unknown>): ChatTurn[] {
  if (!Array.isArray(body.history)) return [];
  const turns: ChatTurn[] = [];
  for (const h of body.history) {
    if (!h || typeof h !== "object") continue;
    const { role, text } = h as Record<string, unknown>;
    if ((role !== "user" && role !== "assistant") || typeof text !== "string" || !text.trim()) continue;
    turns.push({ role, text: text.trim().slice(0, MAX_TURN_CHARS) });
  }
  return turns.slice(-MAX_HISTORY);
}

/** A message for a form sent with no text. */
function formMessage(f: TripForm, lang: Lang): string {
  const interests = f.interests?.join("، ") ?? "";
  return lang === "ar"
    ? `أريد خطة رحلة ${f.days} أيام${f.city ? ` في ${f.city}` : ""}${interests ? `، اهتماماتي: ${interests}` : ""}`
    : `Plan a ${f.days}-day trip${f.city ? ` in ${f.city}` : ""}${interests ? `; interests: ${interests}` : ""}`;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Use POST" }, 405);

  const trace = new Trace();
  const started = Date.now();
  try {
    const body = await req.json().catch(() => ({}));
    const form = readForm(body);
    let message = typeof body.message === "string" ? body.message.trim().slice(0, MAX_MESSAGE_CHARS) : "";
    const lang: Lang = body.lang === "ar" || body.lang === "en"
      ? body.lang
      : message ? detectLang(message) : "ar";
    if (!message && form?.days) message = formMessage(form, lang);
    if (!message) return json({ ok: false, error: "message is required" }, 400);

    // Signed-in users only (the anon key alone is refused), max 20 requests / hour each.
    const auth = req.headers.get("Authorization");
    const userId = await userFromAuth(auth);
    if (!userId || !auth) return json({ ok: false, code: "auth", error: "Sign in required" }, 401);
    const [quota, catalog] = await Promise.all([useQuota(auth), loadCatalog()]);
    if (quota && !quota.allowed) {
      return json({
        ok: false,
        code: "rate_limited",
        error: `rate_limited: ${quota.max_per_hour} requests per hour; retry in ${quota.retry_after_minutes} min`,
        retry_after_minutes: quota.retry_after_minutes,
      }, 429);
    }

    const out = await withDeadline(requestDeadline(started), () =>
      runOrchestrator({ message, lang, form, history: readHistory(body) }, catalog, trace));
    console.log(
      `agents: ${out.intent} in ${((Date.now() - started) / 1000).toFixed(1)} s, ` +
        `steps ${trace.steps.length}, revisions ${out.revisions.length}${out.time_limited ? ", time-limited" : ""}`,
    );

    const saved = await saveResults({
      authHeader: auth,
      saveChat: body.save_chat !== false,
      userMessage: message,
      answer: out.answer,
      trip: out.plan
        ? {
          request: {
            message, lang, form: form ?? null, intent: out.intent,
            city_ids: out.city_ids, interests: out.interests, dates: out.dates,
          },
          plan: {
            answer: out.answer, plan: out.plan, prep: out.prep, places: out.places,
            place_ids: out.place_ids, revisions: out.revisions,
          },
          trace: trace.steps,
        }
        : null,
    });

    return json({ ok: true, model: lastModelUsed, ...out, saved, trace });
  } catch (e) {
    const error = e instanceof Error ? e.message : String(e);
    console.error(`agents: failed after ${((Date.now() - started) / 1000).toFixed(1)} s: ${error}`);
    return json({ ok: false, error, trace }, 500);
  }
});
