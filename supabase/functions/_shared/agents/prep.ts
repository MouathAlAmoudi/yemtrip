// Agent 5 — Visit Preparation: weather + tips + plan review.

import { callGeminiJson } from "../gemini.ts";
import { Lang, langRule } from "../lang.ts";
import { PREP_SCHEMA, PREP_SYSTEM } from "../prompts/prep.ts";
import { DayWeather, getDayWeather, WeatherCache } from "../weather.ts";
import type { Catalog } from "../catalog.ts";
import type { PlanDay, TripPlan } from "./planner.ts";

export interface PrepInput {
  lang: Lang;
  plan: TripPlan;
  /** Fallback location when a day has no located place (e.g. the trip's city). */
  fallback: { lat: number; lng: number };
}

export interface PrepOutput {
  weather: (DayWeather & { day: number; summary: string })[];
  clothing: string[];
  items: string[];
  safety: string[];
  place_tips: { type: "coast" | "mountains" | "desert" | "old_city"; tip: string }[];
  needs_revision: boolean;
  problems: { day: number; issue: string }[];
  feedback: string;
}

type RawPrep = Omit<PrepOutput, "weather"> & { days: { day: number; weather: string }[] };

const SLOTS = ["morning", "afternoon", "evening"] as const;

/** Day location = average of its places; else the previous day's location. */
function dayLocations(plan: TripPlan, fallback: { lat: number; lng: number }) {
  let last = fallback;
  return plan.days.map((d) => {
    const pts = SLOTS.map((s) => d[s]).filter((x) => x.lat != null && x.lng != null);
    if (pts.length) {
      last = {
        lat: pts.reduce((a, p) => a + p.lat!, 0) / pts.length,
        lng: pts.reduce((a, p) => a + p.lng!, 0) / pts.length,
      };
    }
    return last;
  });
}

function dayLine(d: PlanDay, catalog: Catalog): string {
  const slot = (s: (typeof SLOTS)[number]) => {
    const x = d[s];
    const db = x.place_id ? catalog.byId.get(x.place_id) : undefined;
    const place = x.place_name
      ? `${x.place_name}${db ? ` [${db.type}, ${db.category}]` : ""}`
      : "(no place)";
    const travel = x.travel_minutes != null
      ? ` (drive ~${x.travel_minutes} min${x.from_previous_day ? " from last night's city" : ""})`
      : "";
    return `${s}: ${place}${travel} — ${x.activity}`;
  };
  const night = d.overnight_city_name ? ` (night in ${d.overnight_city_name})` : "";
  return `Day ${d.day} (${d.date}): ${d.title}${night}\n  ${SLOTS.map(slot).join("\n  ")}`;
}

function weatherLine(day: number, w: DayWeather): string {
  if (w.source === "none") return `Day ${day}: no data (use seasonal knowledge)`;
  return `Day ${day}: source=${w.source}${w.source === "last_year" ? ` (${w.data_date})` : ""}, ` +
    `elevation ${w.elevation_m ?? "?"} m, max ${w.temp_max}°C, min ${w.temp_min}°C, ` +
    `rain ${w.precipitation_mm} mm${w.rain_chance != null ? ` (${w.rain_chance}% chance)` : ""}, ` +
    `wind ${w.wind_max_kmh} km/h${w.uv_max != null ? `, UV ${w.uv_max}` : ""}` +
    `${w.rainy ? ", RAINY" : ""}${w.very_hot ? ", VERY HOT" : ""}`;
}

export async function runPrep(input: PrepInput, catalog: Catalog, cache: WeatherCache): Promise<PrepOutput> {
  const locs = dayLocations(input.plan, input.fallback);
  const weather = await Promise.all(
    input.plan.days.map((d, i) => getDayWeather(d.date, locs[i].lat, locs[i].lng, cache)),
  );

  const prompt = `PLAN:\n${input.plan.days.map((d) => dayLine(d, catalog)).join("\n")}\n\n` +
    `WEATHER (Open-Meteo):\n${input.plan.days.map((d, i) => weatherLine(d.day, weather[i])).join("\n")}`;

  const raw = await callGeminiJson<RawPrep>(prompt, {
    system: `${PREP_SYSTEM}\n- ${langRule(input.lang)}`,
    schema: PREP_SCHEMA,
    temperature: 0.2,
  });

  const needs = Boolean(raw.needs_revision) && (raw.feedback ?? "").trim().length > 0;
  return {
    weather: input.plan.days.map((d, i) => ({
      ...weather[i],
      day: d.day,
      summary: raw.days?.find((x) => x.day === d.day)?.weather ?? "",
    })),
    clothing: raw.clothing ?? [],
    items: raw.items ?? [],
    safety: raw.safety ?? [],
    place_tips: raw.place_tips ?? [],
    needs_revision: needs,
    problems: needs ? raw.problems ?? [] : [],
    feedback: needs ? raw.feedback : "",
  };
}

/** A place for a prep-only question (no trip plan), e.g. "what to wear in Socotra?". */
export interface VisitSpot {
  name: string;
  /** "landmark/nature", "city"… — context for the model. */
  kind: string;
  lat: number;
  lng: number;
}

export interface VisitPrepInput {
  lang: Lang;
  spots: VisitSpot[];
  /** Visit dates (YYYY-MM-DD); weather is taken at the first spot. */
  dates: string[];
  /** The user's question, so the tips answer it. */
  question: string;
}

/** Visit Preparation without a plan: weather + clothing/items/safety tips, no review. */
export async function runVisitPrep(input: VisitPrepInput, cache: WeatherCache): Promise<PrepOutput> {
  const at = input.spots[0];
  const weather = await Promise.all(input.dates.map((d) => getDayWeather(d, at.lat, at.lng, cache)));
  const prompt = `NO PLAN — the traveler only asks how to prepare for a visit. Skip JOB 2: ` +
    `set "needs_revision" false, "problems" [] and "feedback" "". Number the days 1..${input.dates.length}.\n` +
    `QUESTION:\n${input.question}\n\nVISIT:\n` +
    input.spots.map((s) => `- ${s.name} [${s.kind}]`).join("\n") +
    `\nDates: ${input.dates.join(", ")}\n\nWEATHER (Open-Meteo, at ${at.name}):\n` +
    weather.map((w, i) => weatherLine(i + 1, w)).join("\n");

  const raw = await callGeminiJson<RawPrep>(prompt, {
    system: `${PREP_SYSTEM}\n- ${langRule(input.lang)}`,
    schema: PREP_SCHEMA,
    temperature: 0.2,
  });
  return {
    weather: weather.map((w, i) => ({
      ...w,
      day: i + 1,
      summary: raw.days?.find((x) => x.day === i + 1)?.weather ?? "",
    })),
    clothing: raw.clothing ?? [],
    items: raw.items ?? [],
    safety: raw.safety ?? [],
    place_tips: raw.place_tips ?? [],
    needs_revision: false,
    problems: [],
    feedback: "",
  };
}
