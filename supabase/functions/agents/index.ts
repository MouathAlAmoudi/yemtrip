// YEMAI — single entry point for all agents.
// The Orchestrator (agent 1) routes the message, runs only the agents it needs
// (Discovery, Expert, Trip Planner ⇄ Visit Preparation) and composes one answer.
// For a signed-in user: chat messages → chat_messages, a finished plan + trace → trips.
//
// POST { message, lang?, history?: [{role: "user"|"assistant", text}] (last 10),
//        form?: {city, days, interests[], start_date, place_ids[]}, save_chat?: boolean }
// Top-level days / start_date are still read as form fields (kept for old clients).
// Limits on every field: _shared/input.ts. Errors: _shared/errors.ts. Docs: docs/agents.md.

import { lastModelUsed, withDeadline } from "../_shared/gemini.ts";
import { Trace } from "../_shared/trace.ts";
import { loadCatalog } from "../_shared/catalog.ts";
import { detectLang, Lang } from "../_shared/lang.ts";
import { runOrchestrator, TripForm } from "../_shared/agents/orchestrator.ts";
import { saveResults, useQuota, userFromAuth } from "../_shared/save.ts";
import { readBody, readForm, readHistory, readMessage } from "../_shared/input.ts";
import { ErrorCode, errorCode, HTTP_STATUS, logText, safeErrorBody } from "../_shared/errors.ts";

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

/** A message for a form sent with no text. */
function formMessage(f: TripForm, lang: Lang): string {
  const interests = f.interests?.join("، ") ?? "";
  return lang === "ar"
    ? `أريد خطة رحلة ${f.days} أيام${f.city ? ` في ${f.city}` : ""}${interests ? `، اهتماماتي: ${interests}` : ""}`
    : `Plan a ${f.days}-day trip${f.city ? ` in ${f.city}` : ""}${interests ? `; interests: ${interests}` : ""}`;
}

/** A safe error reply: a code + a generic Arabic message, never internal detail. */
function fail(code: ErrorCode, extra: Record<string, unknown> = {}): Response {
  return json(safeErrorBody(code, extra), HTTP_STATUS[code]);
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return fail("bad_request");

  const trace = new Trace();
  const started = Date.now();
  try {
    const read = await readBody(req);
    if ("error" in read) return fail(read.error);
    const body = read.body;
    const form = readForm(body);
    let message = readMessage(body);
    const lang: Lang = body.lang === "ar" || body.lang === "en"
      ? body.lang
      : message ? detectLang(message) : "ar";
    if (!message && form?.days) message = formMessage(form, lang);
    if (!message) return fail("bad_request");

    // Signed-in users only (the anon key alone is refused), max 20 requests / hour each.
    const auth = req.headers.get("Authorization");
    const userId = await userFromAuth(auth);
    if (!userId || !auth) return fail("auth");
    const [quota, catalog] = await Promise.all([useQuota(auth), loadCatalog()]);
    // Fail closed: if the limit cannot be checked, nothing runs.
    if (!quota) return fail("busy");
    if (!quota.allowed) {
      return fail("rate_limited", {
        max_per_hour: quota.max_per_hour,
        retry_after_minutes: quota.retry_after_minutes,
      });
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
    const code = errorCode(e);
    console.error(`agents: failed (${code}) after ${((Date.now() - started) / 1000).toFixed(1)} s: ${logText(e)}`);
    return fail(code, { trace });
  }
});
