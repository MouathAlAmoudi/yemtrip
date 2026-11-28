// Agent 4 — Trip Planner.
// Code does the geography (distances, nearby groups, travel times);
// Gemini orders the days and writes the reasons.

import { callGeminiJson } from "../gemini.ts";
import { clusterByDistance, distanceKm, travelMinutes } from "../geo.ts";
import { Lang, langRule } from "../lang.ts";
import { PLANNER_SCHEMA, PLANNER_SYSTEM } from "../prompts/planner.ts";
import type { City } from "../catalog.ts";
import type { DiscoveredPlace } from "./discovery.ts";
import type { PlaceDetails } from "./expert.ts";

export interface PlannerInput {
  lang: Lang;
  days: number;
  /** Trip dates, one ISO date (YYYY-MM-DD) per day. */
  dates: string[];
  places: (DiscoveredPlace & { details: PlaceDetails | null })[];
  /** Catalog cities: where the traveler can spend the night. */
  cities: City[];
  /** Weather by date for the trip areas (fetched before planning), or "". */
  weather?: string;
  /** Reviewer feedback (Visit Preparation) for a revision round. */
  feedback?: string;
  previousPlan?: TripPlan;
}

export interface PlanSlot {
  place_id: string | null;
  place_name: string | null;
  activity: string;
  lat: number | null;
  lng: number | null;
  /** From the previous place of the same day; for a day's first place, from the city of last night. */
  distance_km: number | null;
  travel_minutes: number | null;
  /** True when the travel starts from the city where the traveler slept. */
  from_previous_day: boolean;
  /** A slot with no place that is the drive to another city (else null). */
  move_to_city_id: string | null;
  move_to_city_name: string | null;
}

export interface PlanDay {
  day: number;
  date: string;
  title: string;
  reason: string;
  /** City where the traveler sleeps at the end of this day. */
  overnight_city_id: string | null;
  overnight_city_name: string | null;
  morning: PlanSlot;
  afternoon: PlanSlot;
  evening: PlanSlot;
}

export interface RemovedPlace {
  place_id: string | null;
  place_name: string;
  reason: string;
}

export interface TripPlan {
  summary: string;
  changes: string;
  /** Places left out of the plan, each with the reason (should be rare). */
  removed: RemovedPlace[];
  days: PlanDay[];
}

interface RawSlot { place_id: string; activity: string; move_to_city_id?: string }
interface RawPlan {
  summary: string;
  changes: string;
  removed?: { place_id: string; reason: string }[];
  days: { day: number; title: string; reason: string; overnight_city_id?: string; morning: RawSlot; afternoon: RawSlot; evening: RawSlot }[];
}

const SLOTS = ["morning", "afternoon", "evening"] as const;
/** A forgotten place is put back only into a day with a place this close (km). */
const AUTO_PLACE_KM = 150;

/** Places get a stable key: db id, or "ext1", "ext2"… for external ones. */
function keyed(places: PlannerInput["places"]) {
  let n = 0;
  return places.map((p) => ({ ...p, key: p.id ?? `ext${++n}` }));
}

export async function runPlanner(input: PlannerInput): Promise<TripPlan> {
  const places = keyed(input.places);
  const located = places.filter((p) => p.lat != null && p.lng != null);
  const groups = clusterByDistance(
    located.map((p) => ({ id: p.key, lat: p.lat!, lng: p.lng! })),
    input.days,
  );

  const placeLines = places.map((p) =>
    `- id="${p.key}" | ${p.name} | ${p.city}` +
    (p.details?.best_time ? ` | best time: ${p.details.best_time}` : "") +
    (p.details?.activities?.length ? ` | activities: ${p.details.activities.join("; ")}` : "") +
    (p.lat == null ? " | location unknown" : "")
  ).join("\n");
  const groupLines = groups.map((g, i) => `Group ${i + 1}: ${g.map((p) => p.id).join(", ")}`).join("\n");
  const distLines: string[] = [];
  for (let i = 0; i < located.length; i++) {
    for (let j = i + 1; j < located.length; j++) {
      const km = distanceKm(
        { lat: located[i].lat!, lng: located[i].lng! },
        { lat: located[j].lat!, lng: located[j].lng! },
      );
      distLines.push(`${located[i].key} ↔ ${located[j].key}: ${Math.round(km)} km, ~${travelMinutes(km)} min`);
    }
  }

  const cityById = new Map(input.cities.map((c) => [c.id, c]));
  const cityName = (c: City) => (input.lang === "ar" ? c.name_ar : c.name_en);
  const cityLines = input.cities.map((c) => {
    const near = located.length
      ? Math.round(Math.min(...located.map((p) => distanceKm(c, { lat: p.lat!, lng: p.lng! }))))
      : null;
    return `- ${c.id} | ${cityName(c)}` + (near != null ? ` | ${near} km from the nearest trip place` : "");
  }).join("\n");

  let prompt = `TRIP: ${input.days} days, dates: ${input.dates.join(", ")}\n\n` +
    `PLACES:\n${placeLines}\n\nNEARBY GROUPS (by distance):\n${groupLines}\n\n` +
    `DISTANCES / TRAVEL TIMES (by car, estimated):\n${distLines.join("\n")}\n\n` +
    `CITIES FOR THE NIGHT (id | name):\n${cityLines}`;
  if (input.weather) prompt += `\n\nWEATHER BY DATE (Open-Meteo):\n${input.weather}`;
  if (input.feedback) {
    prompt += `\n\nPREVIOUS PLAN (keep its places; reorder / move them):\n${compactPlan(input.previousPlan, places)}` +
      `\n\nFEEDBACK FROM REVIEWER (fix all of it):\n${input.feedback}`;
  }

  const raw = await callGeminiJson<RawPlan>(prompt, {
    system: `${PLANNER_SYSTEM}\n- Return exactly ${input.days} days.\n- ${langRule(input.lang)}`,
    schema: PLANNER_SCHEMA,
    temperature: 0.3,
  });

  // 1) Assign places to slots: real ids only, each place once.
  const byKey = new Map(places.map((p) => [p.key, p]));
  const used = new Set<string>();
  type Cell = { key: string | null; activity: string; moveTo?: City };
  const grid: { raw: RawPlan["days"][number] | undefined; cells: Cell[] }[] = [];
  for (let d = 0; d < input.days; d++) {
    const r = raw.days?.find((x) => x.day === d + 1) ?? raw.days?.[d];
    const cells = SLOTS.map((s) => {
      const rs = r?.[s];
      const ok = !!rs?.place_id && byKey.has(rs.place_id) && !used.has(rs.place_id);
      if (ok) used.add(rs!.place_id);
      // A drive slot only when there is no place in it.
      const moveTo = !ok && rs?.move_to_city_id ? cityById.get(rs.move_to_city_id) : undefined;
      return { key: ok ? rs!.place_id : null, activity: rs?.activity ?? "", moveTo };
    });
    grid.push({ raw: r, cells });
  }

  // 2) Places the model forgot: removed with a reason, or put back into a free
  //    slot of the nearest day (the code never silently drops a place).
  const reasons = new Map((raw.removed ?? []).map((x) => [x.place_id, x.reason]));
  const removed: RemovedPlace[] = [];
  for (const p of places) {
    if (used.has(p.key)) continue;
    const given = reasons.get(p.key)?.trim();
    if (given) {
      removed.push({ place_id: p.id, place_name: p.name, reason: given });
      continue;
    }
    let best: { d: number; slot: number; km: number } | null = null;
    grid.forEach((g, d) => {
      const slot = g.cells.findIndex((c) => !c.key && !c.moveTo);
      if (slot < 0) return;
      const dayPlaces = g.cells
        .map((c) => (c.key ? byKey.get(c.key) : undefined))
        .filter((x) => x?.lat != null && x?.lng != null)
        .map((x) => ({ lat: x!.lat!, lng: x!.lng! }));
      const km = p.lat == null || dayPlaces.length === 0
        ? (dayPlaces.length === 0 ? 0 : AUTO_PLACE_KM)
        : Math.min(...dayPlaces.map((x) => distanceKm(x, { lat: p.lat!, lng: p.lng! })));
      if (km <= AUTO_PLACE_KM && (!best || km < best.km)) best = { d, slot, km };
    });
    if (best) {
      const { d, slot } = best as { d: number; slot: number; km: number };
      const act = p.details?.activities?.[0];
      grid[d].cells[slot] = {
        key: p.key,
        activity: act ?? (input.lang === "ar" ? `زيارة ${p.name}` : `Visit ${p.name}`),
      };
      used.add(p.key);
    } else {
      const full = grid.every((g) => g.cells.every((c) => c.key || c.moveTo));
      removed.push({
        place_id: p.id,
        place_name: p.name,
        reason: full
          ? (input.lang === "ar"
            ? "لا يوجد وقت فارغ في الخطة لزيارته؛ يمكن إضافته إذا زادت أيام الرحلة."
            : "There is no free time slot left in the plan; it fits if the trip has more days.")
          : (input.lang === "ar"
            ? "لا يوجد يوم في الخطة قريب منه بما يكفي، وزيارته تحتاج إلى سفر طويل."
            : "No day of the plan is close enough to it; visiting it needs a long drive."),
      });
    }
  }

  // 3) Rebuild with real data: names, coordinates, travel times.
  //    Each day starts from the city where the traveler slept the night before.
  const days: PlanDay[] = [];
  let prev: { lat: number; lng: number } | null = null; // last night's city, then each place
  grid.forEach(({ raw: r, cells }, d) => {
    let placedToday = false;
    let lastToday: { lat: number; lng: number } | null = null;
    const slots = {} as Record<(typeof SLOTS)[number], PlanSlot>;
    SLOTS.forEach((s, i) => {
      const p = cells[i].key ? byKey.get(cells[i].key!) : undefined;
      const move = cells[i].moveTo;
      const target = p?.lat != null && p?.lng != null
        ? { lat: p.lat, lng: p.lng }
        : move ? { lat: move.lat, lng: move.lng } : null;
      const hasPos = target != null;
      const km = target && prev ? distanceKm(prev, target) : null;
      slots[s] = {
        place_id: p?.id ?? null,
        place_name: p?.name ?? null,
        activity: cells[i].activity,
        lat: p?.lat ?? null,
        lng: p?.lng ?? null,
        distance_km: km == null ? null : Math.round(km),
        travel_minutes: km == null ? null : travelMinutes(km),
        from_previous_day: km != null && !placedToday,
        move_to_city_id: move?.id ?? null,
        move_to_city_name: move ? cityName(move) : null,
      };
      if (hasPos) {
        prev = lastToday = target;
        placedToday = true;
      }
    });
    // Overnight city: the planner's choice if it exists, else the city nearest
    // to the day's last place (else keep last night's city).
    let night = r?.overnight_city_id ? cityById.get(r.overnight_city_id) : undefined;
    const ref = lastToday ?? prev;
    if (!night && ref && input.cities.length) {
      night = input.cities.reduce((a, b) => (distanceKm(a, ref) <= distanceKm(b, ref) ? a : b));
    }
    if (night) prev = { lat: night.lat, lng: night.lng };
    days.push({
      day: d + 1,
      date: input.dates[d] ?? "",
      title: r?.title ?? "",
      reason: r?.reason ?? "",
      overnight_city_id: night?.id ?? null,
      overnight_city_name: night ? cityName(night) : null,
      ...slots,
    });
  });
  return { summary: raw.summary ?? "", changes: raw.changes ?? "", removed, days };
}

/** Previous plan as short lines: "Day 1: morning=shibam (activity) | ...". */
function compactPlan(plan: TripPlan | undefined, places: ReturnType<typeof keyed>): string {
  if (!plan) return "(none)";
  const keyOf = (s: PlanSlot) =>
    s.place_id ?? places.find((p) => p.id == null && p.name === s.place_name)?.key ?? "";
  return plan.days.map((d) =>
    `Day ${d.day} (${d.title}, night in ${d.overnight_city_id ?? "?"}): ` +
    SLOTS.map((s) =>
      `${s}=${keyOf(d[s]) || (d[s].move_to_city_id ? `drive→${d[s].move_to_city_id}` : "-")} (${d[s].activity})`
    ).join(" | ")
  ).join("\n");
}

/** Reads the number of days from the message (e.g. "3 أيام", "٣ ايام", "5 days"). */
export function daysFromMessage(text: string): number | null {
  const t = text.replace(/[٠-٩]/g, (c) => String(c.charCodeAt(0) - 0x0660));
  const m = t.match(/(\d+)\s*(?:أيام|ايام|يوم|days?|nights?|ليال|ليالي)/i);
  if (m) return Number(m[1]);
  if (/يومين/.test(t)) return 2;
  if (/(^|\s)يوم(\s|$)/.test(t)) return 1;
  return null;
}

/** ISO dates for each trip day, starting at `start`. */
export function tripDates(start: string, days: number): string[] {
  const d0 = new Date(`${start}T00:00:00Z`);
  return Array.from({ length: days }, (_, i) =>
    new Date(d0.getTime() + i * 86_400_000).toISOString().slice(0, 10));
}
