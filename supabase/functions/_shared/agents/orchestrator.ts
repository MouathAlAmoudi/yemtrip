// Agent 1 — Orchestrator.
// 1) route: understand the message (Gemini, or the "Plan my trip" form) → intent.
// 2) run only the agents that intent needs, in order.
// 3) compose: one final answer (Gemini) from all the agents' results.

import { callGeminiJson } from "../gemini.ts";
import { Trace } from "../trace.ts";
import { Catalog, City } from "../catalog.ts";
import { Lang, langRule } from "../lang.ts";
import { DiscoveredPlace, runDiscovery } from "./discovery.ts";
import { PlaceDetails, runExpert } from "./expert.ts";
import { daysFromMessage, PlanSlot, runPlanner, TripPlan, tripDates } from "./planner.ts";
import { PrepOutput, runPrep, runVisitPrep, VisitSpot } from "./prep.ts";
import { checkPlanOrder, OrderCheck } from "./order_check.ts";
import type { WeatherCache } from "../weather.ts";
import {
  COMPOSE_SCHEMA,
  COMPOSE_SYSTEM,
  ROUTE_SCHEMA,
  ROUTE_SYSTEM,
} from "../prompts/orchestrator.ts";

const MAX_DAYS = 7;
const DEFAULT_TRIP_DAYS = 3;
const PREP_DAYS = 3; // weather days for a "prepare" question with no dates
const MAX_REVISIONS = 2;

export type Intent = "trip" | "discover" | "place_info" | "prepare" | "general" | "off_topic";

/** Optional data from the "Plan my trip" form. */
export interface TripForm {
  /** City id or name (ar/en). */
  city?: string;
  days?: number;
  interests?: string[];
  /** YYYY-MM-DD */
  start_date?: string;
  /** Catalog places the user picked ("Add to my plan"); always kept in the plan. */
  place_ids?: string[];
}

/** One earlier chat message (the app sends the last 10). */
export interface ChatTurn {
  role: "user" | "assistant";
  text: string;
}

export interface OrchestratorInput {
  message: string;
  lang: Lang;
  form?: TripForm;
  /** Earlier messages of this conversation, oldest first. */
  history?: ChatTurn[];
}

export interface Route {
  intent: Intent;
  by: "form" | "gemini";
  city_ids: string[];
  place_ids: string[];
  days: number;
  start_date: string;
  interests: string[];
  reason: string;
  /** The message rewritten to stand alone using the history ("and hotels?" → "hotels in Mukalla"). */
  standalone: string;
}

export type PlaceResult = DiscoveredPlace & { details: PlaceDetails | null };

export interface Revision {
  round: number;
  /** source: "order_check" (code) or "prep" (Visit Preparation). */
  problems: { day: number; issue: string; source: "order_check" | "prep" }[];
  feedback: string;
}

export interface OrchestratorOutput {
  lang: Lang;
  intent: Intent;
  route: Route;
  /** Agents that ran, in order (from the trace). */
  agents_run: string[];
  answer: string;
  follow_ups: string[];
  interests: string[];
  city_ids: string[];
  /** Catalog ids of every place in the answer (for links / map). */
  place_ids: string[];
  places: PlaceResult[];
  expert_answer: string;
  plan: TripPlan | null;
  prep: PrepOutput | null;
  order_check: OrderCheck | null;
  revisions: Revision[];
  dates: string[];
}

function tomorrow(): string {
  return new Date(Date.now() + 86_400_000).toISOString().slice(0, 10);
}

const isDate = (s: unknown): s is string => typeof s === "string" && /^\d{4}-\d{2}-\d{2}$/.test(s);
const clampDays = (n: number) => Math.min(MAX_DAYS, Math.max(1, Math.round(n)));

function findCity(catalog: Catalog, key: string): City | undefined {
  const k = key.trim().toLowerCase();
  return catalog.cities.find((c) =>
    c.id === k || c.name_en.toLowerCase() === k || c.name_ar === key.trim());
}

/** Step 1 — understand the request. A form with days is always a trip (no Gemini call). */
async function route(input: OrchestratorInput, catalog: Catalog): Promise<Route> {
  const f = input.form;
  if (f && Number(f.days) > 0) {
    const city = f.city ? findCity(catalog, f.city) : undefined;
    return {
      intent: "trip",
      by: "form",
      city_ids: city ? [city.id] : [],
      place_ids: [],
      days: clampDays(Number(f.days)),
      start_date: isDate(f.start_date) ? f.start_date : "",
      interests: f.interests ?? [],
      reason: "Trip form with a day count.",
      standalone: input.message,
    };
  }

  const cities = catalog.cities.map((c) => `${c.id}: ${c.name_ar} / ${c.name_en}`).join("\n");
  const places = catalog.places.map((p) => `${p.id}: ${p.name_ar} / ${p.name_en} (${p.city_id})`).join("\n");
  const history = historyText(input.history);
  const raw = await callGeminiJson<Omit<Route, "by">>(
    `CITIES:\n${cities}\n\nPLACES:\n${places}\n\n` +
      (history ? `CONVERSATION SO FAR (oldest first):\n${history}\n\n` : "") +
      `USER MESSAGE:\n${input.message}`,
    { system: ROUTE_SYSTEM, schema: ROUTE_SCHEMA, temperature: 0 },
  );
  const cityIds = new Set(catalog.cities.map((c) => c.id));
  return {
    intent: raw.intent ?? "general",
    by: "gemini",
    city_ids: (raw.city_ids ?? []).filter((id) => cityIds.has(id)),
    place_ids: (raw.place_ids ?? []).filter((id) => catalog.byId.has(id)),
    days: Number(raw.days) > 0 ? clampDays(Number(raw.days)) : 0,
    start_date: isDate(raw.start_date) ? raw.start_date : "",
    interests: raw.interests ?? [],
    reason: raw.reason ?? "",
    standalone: typeof raw.standalone === "string" && raw.standalone.trim() ? raw.standalone.trim() : input.message,
  };
}

/** Earlier chat turns as short lines for the prompts ("" when there are none). */
function historyText(history: ChatTurn[] | undefined, maxChars = 600): string {
  return (history ?? [])
    .map((h) => `${h.role === "user" ? "User" : "YEMAI"}: ${h.text.replace(/\s+/g, " ").slice(0, maxChars)}`)
    .join("\n");
}

/** Text for Discovery: the message plus the form fields, when given. */
function discoveryMessage(input: OrchestratorInput, r: Route, catalog: Catalog): string {
  if (r.by !== "form") return input.message;
  const city = catalog.cities.find((c) => c.id === r.city_ids[0]);
  const parts = [
    city ? `City: ${city.name_en} (${city.name_ar})` : "",
    `Days: ${r.days}`,
    r.interests.length ? `Interests: ${r.interests.join(", ")}` : "",
    input.message,
  ];
  return parts.filter(Boolean).join("\n");
}

/** Catalog places named in the message, in the same shape Discovery returns. */
function namedPlaces(ids: string[], catalog: Catalog, lang: Lang): DiscoveredPlace[] {
  return ids.map((id) => {
    const p = catalog.byId.get(id)!;
    const city = catalog.cities.find((c) => c.id === p.city_id);
    return {
      id: p.id,
      type: p.type,
      name: lang === "ar" ? p.name_ar : p.name_en,
      city: city ? (lang === "ar" ? city.name_ar : city.name_en) : "",
      city_id: p.city_id,
      reason: "",
      from_db: true,
      lat: p.lat,
      lng: p.lng,
    };
  });
}

const slotText = (s: PlanSlot) => s.place_name ? `${s.place_name} — ${s.activity}` : s.activity;

/** Compact results for the compose prompt (keeps tokens low). */
function resultsForCompose(o: Omit<OrchestratorOutput, "answer" | "follow_ups" | "agents_run">): string {
  const r: Record<string, unknown> = { intent: o.intent };
  if (o.expert_answer) r.expert_answer = o.expert_answer;
  if (o.places.length && !o.plan) {
    r.places = o.places.map((p) => ({
      name: p.name, city: p.city, reason: p.reason || undefined,
      history: p.details?.history || undefined, activities: p.details?.activities,
      best_time: p.details?.best_time || undefined, tip: p.details?.tip || undefined,
    }));
  }
  if (o.plan) {
    r.plan = {
      summary: o.plan.summary,
      days: o.plan.days.map((d) => ({
        day: d.day, date: d.date, title: d.title, night_in: d.overnight_city_name,
        morning: slotText(d.morning),
        afternoon: slotText(d.afternoon),
        evening: slotText(d.evening),
      })),
      removed: o.plan.removed.map((x) => `${x.place_name}: ${x.reason}`),
    };
    if (o.revisions.length) {
      r.revisions = o.revisions.map((v) => ({ round: v.round, problems: v.problems.map((p) => p.issue) }));
      r.last_changes = o.plan.changes;
    }
  }
  if (o.prep) {
    r.weather = o.prep.weather.map((w) => ({
      day: w.day, date: w.date, source: w.source, summary: w.summary,
    }));
    r.clothing = o.prep.clothing;
    r.items = o.prep.items;
    r.safety = o.prep.safety;
    r.place_tips = o.prep.place_tips.map((t) => t.tip);
  }
  return JSON.stringify(r);
}

export async function runOrchestrator(
  original: OrchestratorInput,
  catalog: Catalog,
  trace: Trace,
): Promise<OrchestratorOutput> {
  const { lang } = original;

  // ---------- 1. Route ----------
  const r = await trace.step("orchestrator",
    { task: "route", message: original.message, form: original.form, history: original.history?.length ?? 0 },
    () => route(original, catalog), 0,
    (o) => ({
      task: "route", intent: o.intent, by: o.by, days: o.days, city_ids: o.city_ids, place_ids: o.place_ids,
      ...(o.standalone !== original.message ? { standalone: o.standalone } : {}),
    }));
  // The other agents get the follow-up already resolved ("وماذا عن الفنادق؟" → "فنادق المكلا").
  const input: OrchestratorInput = { ...original, message: r.standalone };

  let places: PlaceResult[] = [];
  let interests = r.interests;
  let cityIds = r.city_ids;
  let expertAnswer = "";
  let plan: TripPlan | null = null;
  let prep: PrepOutput | null = null;
  let orderCheck: OrderCheck | null = null;
  const revisions: Revision[] = [];
  let dates: string[] = [];

  const discover = async () => {
    const picked = (input.form?.place_ids ?? []).filter((id) => catalog.byId.has(id));
    const d = await trace.step("discovery", { message: input.message, lang, picked }, async () => {
      const out = await runDiscovery({ message: discoveryMessage(input, r, catalog), lang }, catalog);
      // Places the user picked come first, even if Discovery did not suggest them.
      const missing = namedPlaces(picked.filter((id) => !out.places.some((p) => p.id === id)), catalog, lang);
      out.places = [...missing, ...out.places].slice(0, 6);
      return out;
    }, 0, (o) => ({ places: o.places.map((p) => p.name), interests: o.interests, city_ids: o.city_ids }));
    if (d.interests.length) interests = d.interests;
    if (d.city_ids.length) cityIds = d.city_ids;
    return d.places;
  };
  const expert = async (list: DiscoveredPlace[], question?: string) => {
    const e = await trace.step("expert", { places: list.map((p) => p.id ?? p.name), question },
      () => runExpert({ lang, places: list, question }, catalog), 0,
      (o) => ({ places: o.places.map((p) => p.name), answered: Boolean(o.answer) }));
    expertAnswer = e.answer;
    places = list.map((p, i) => ({ ...p, details: e.places[i] ?? null }));
  };

  // ---------- 2. Run the agents this intent needs ----------
  switch (r.intent) {
    case "trip": {
      await expert(await discover());
      if (places.length === 0) break;
      const days = r.days || clampDays(daysFromMessage(input.message) ?? DEFAULT_TRIP_DAYS);
      dates = tripDates(r.start_date || tomorrow(), days);
      const res = await planLoop(input, catalog, trace, places, cityIds, days, dates);
      ({ plan, prep, orderCheck } = res);
      revisions.push(...res.revisions);
      break;
    }
    case "discover":
      await expert(await discover());
      break;
    case "place_info":
      await expert(r.place_ids.length ? namedPlaces(r.place_ids, catalog, lang) : await discover(), input.message);
      break;
    case "general":
      await expert([], input.message);
      break;
    case "prepare": {
      // Where? Named places, else named cities, else ask Discovery.
      let spots: VisitSpot[] = namedPlaces(r.place_ids, catalog, lang).map((p) => {
        const db = catalog.byId.get(p.id!)!;
        return { name: p.name, kind: `${db.type}, ${db.category}`, lat: db.lat, lng: db.lng };
      });
      if (!spots.length) {
        spots = r.city_ids.map((id) => catalog.cities.find((c) => c.id === id)!)
          .map((c) => ({ name: lang === "ar" ? c.name_ar : c.name_en, kind: "city", lat: c.lat, lng: c.lng }));
      }
      if (!spots.length) {
        const found = (await discover()).filter((p) => p.lat != null);
        places = found.map((p) => ({ ...p, details: null }));
        spots = found.slice(0, 3).map((p) => ({ name: p.name, kind: p.type, lat: p.lat!, lng: p.lng! }));
      } else if (r.place_ids.length) {
        places = namedPlaces(r.place_ids, catalog, lang).map((p) => ({ ...p, details: null }));
      }
      if (!spots.length) break;
      dates = tripDates(r.start_date || tomorrow(), r.days || PREP_DAYS);
      const cache: WeatherCache = new Map();
      prep = await trace.step("prep", { mode: "visit", spots: spots.map((s) => s.name), dates },
        () => runVisitPrep({ lang, spots, dates, question: input.message }, cache), 0, prepDetails);
      break;
    }
    case "off_topic":
      break;
  }

  // ---------- 3. Compose one answer ----------
  const ids = new Set<string>();
  for (const p of places) if (p.id) ids.add(p.id);
  for (const d of plan?.days ?? []) {
    for (const s of [d.morning, d.afternoon, d.evening]) if (s.place_id) ids.add(s.place_id);
  }
  const partial = {
    lang, intent: r.intent, route: r, interests, city_ids: cityIds, place_ids: [...ids], places,
    expert_answer: expertAnswer, plan, prep, order_check: orderCheck, revisions, dates,
  };
  const composed = await trace.step("orchestrator", { task: "compose", intent: r.intent }, () =>
    callGeminiJson<{ answer: string; follow_ups: string[] }>(
      (original.history?.length ? `CONVERSATION SO FAR:\n${historyText(original.history.slice(-4), 300)}\n\n` : "") +
        `USER MESSAGE:\n${original.message}\n` +
        (r.standalone !== original.message ? `(meaning: ${r.standalone})\n` : "") +
        `\nRESULTS:\n${resultsForCompose(partial)}`,
      { system: `${COMPOSE_SYSTEM}\n- ${langRule(lang)}`, schema: COMPOSE_SCHEMA, temperature: 0.3 },
    ), 0, (o) => ({ task: "compose", chars: (o.answer ?? "").length, follow_ups: (o.follow_ups ?? []).length }));

  const agentsRun: string[] = [];
  for (const s of trace.steps) if (!agentsRun.includes(s.agent)) agentsRun.push(s.agent);

  return {
    ...partial,
    agents_run: agentsRun,
    answer: composed.answer ?? "",
    follow_ups: (composed.follow_ups ?? []).slice(0, 3),
  };
}

const planDetails = (p: TripPlan) => ({
  days: p.days.map((d) => ({
    day: d.day,
    title: d.title,
    places: [d.morning, d.afternoon, d.evening].map((s) => s.place_name).filter(Boolean),
  })),
  changes: p.changes,
  removed: p.removed.map((x) => x.place_name),
});

const prepDetails = (p: PrepOutput) => ({
  needs_revision: p.needs_revision,
  problems: p.problems,
  weather: p.weather.map((w) => ({
    day: w.day, date: w.date, source: w.source, temp_max: w.temp_max, rainy: w.rainy, very_hot: w.very_hot,
  })),
});

/** Trip Planner ⇄ (order check + Visit Preparation), max 2 revision rounds. */
async function planLoop(
  input: OrchestratorInput,
  catalog: Catalog,
  trace: Trace,
  places: PlaceResult[],
  cityIds: string[],
  days: number,
  dates: string[],
) {
  const { lang } = input;
  let plan: TripPlan = await trace.step(
    "planner",
    { days, dates, places: places.map((p) => p.id ?? p.name) },
    () => runPlanner({ lang, days, dates, places, cities: catalog.cities }),
    0,
    planDetails,
  );

  const city = catalog.cities.find((c) => c.id === cityIds[0]);
  const firstPlace = places.find((p) => p.lat != null);
  const fallback = city ?? (firstPlace
    ? { lat: firstPlace.lat!, lng: firstPlace.lng! }
    : { lat: 15.35, lng: 44.21 }); // Sana'a
  const cache: WeatherCache = new Map();
  const revisions: Revision[] = [];
  let prep: PrepOutput;
  let orderCheck: OrderCheck;

  for (let round = 0; ; round++) {
    const current: TripPlan = plan;
    orderCheck = await trace.step(
      "order_check",
      { round, days: current.days.length },
      () => Promise.resolve(checkPlanOrder(current, catalog.cities, lang)),
      round,
      (o) => ({ problems: o.problems }),
    );
    prep = await trace.step(
      "prep",
      { round, days: current.days.map((d) => `${d.date}: ${d.title}`) },
      () => runPrep({ lang, plan: current, fallback }, catalog, cache),
      round,
      prepDetails,
    );
    const hasOrder = orderCheck.problems.length > 0;
    if ((!prep.needs_revision && !hasOrder) || round >= MAX_REVISIONS) break;
    const fb = [
      hasOrder ? `ORDER PROBLEMS (slot order does not match where the traveler is):\n${orderCheck.feedback}` : "",
      prep.needs_revision ? `VISIT PREPARATION REVIEW:\n${prep.feedback}` : "",
    ].filter(Boolean).join("\n\n");
    revisions.push({
      round: round + 1,
      problems: [
        ...orderCheck.problems.map((p) => ({ ...p, source: "order_check" as const })),
        ...(prep.needs_revision ? prep.problems : []).map((p) => ({ ...p, source: "prep" as const })),
      ],
      feedback: fb,
    });
    plan = await trace.step(
      "planner",
      { round: round + 1, feedback: fb },
      () => runPlanner({ lang, days, dates, places, cities: catalog.cities, feedback: fb, previousPlan: current }),
      round + 1,
      planDetails,
    );
  }
  return { plan, prep, orderCheck, revisions };
}
