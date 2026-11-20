// Code check (no Gemini): does the order of the slots match where the traveler
// actually is? Walks each day from last night's city through every place and
// every "drive to city" slot. Problems go back to the Trip Planner as feedback.

import type { City } from "../catalog.ts";
import { distanceKm } from "../geo.ts";
import type { Lang } from "../lang.ts";
import type { PlanSlot, TripPlan } from "./planner.ts";

/** Two points closer than this are "the same town". */
export const NEAR_KM = 50;

export interface OrderProblem {
  day: number;
  /** Shown to the user, in the reply language. */
  issue: string;
}

export interface OrderCheck {
  problems: OrderProblem[];
  /** Concrete instructions for the Trip Planner ("" when no problem). */
  feedback: string;
}

const SLOTS = ["morning", "afternoon", "evening"] as const;
const SLOT_AR: Record<string, string> = { morning: "الصباح", afternoon: "الظهيرة", evening: "المساء" };

interface Loc { lat: number; lng: number; name: string }

export function checkPlanOrder(plan: TripPlan, cities: City[], lang: Lang): OrderCheck {
  const cityById = new Map(cities.map((c) => [c.id, c]));
  const nameOf = (c: City) => (lang === "ar" ? c.name_ar : c.name_en);
  const slotName = (s: string) => (lang === "ar" ? SLOT_AR[s] : s);
  const km = (a: Loc, b: { lat: number; lng: number }) => Math.round(distanceKm(a, b));
  const problems: OrderProblem[] = [];
  const fb: string[] = [];

  let night: Loc | null = null; // where the traveler slept
  for (const d of plan.days) {
    let loc: Loc | null = night;
    /** Set after a "drive to city" slot: later places of the day must be near it. */
    let movedTo: { loc: Loc; slot: string } | null = null;
    /** Towns already reported today (to avoid a duplicate night problem). */
    const flagged = new Set<string>();

    for (const s of SLOTS) {
      const x: PlanSlot = d[s];
      if (x.place_id || x.place_name) {
        if (x.lat == null || x.lng == null) continue;
        const here = { lat: x.lat, lng: x.lng, name: x.place_name ?? "" };
        if (movedTo && km(movedTo.loc, here) > NEAR_KM) {
          const dist = km(movedTo.loc, here);
          problems.push({
            day: d.day,
            issue: lang === "ar"
              ? `في ${slotName(movedTo.slot)} ينتقل المسافر إلى ${movedTo.loc.name}، ثم في ${slotName(s)} يزور ${here.name} الذي يبعد ${dist} كم عنها.`
              : `In the ${movedTo.slot} the traveler drives to ${movedTo.loc.name}, but in the ${s} visits ${here.name}, ${dist} km away.`,
          });
          fb.push(`Day ${d.day}: the ${movedTo.slot} slot drives to ${movedTo.loc.name}, then the ${s} slot is ${here.name} (${dist} km from it). ` +
            `Visit ${here.name} BEFORE the drive (move it to an earlier slot) or move it to a day spent near it.`);
        }
        loc = here;
        movedTo = null;
        continue;
      }
      const city = x.move_to_city_id ? cityById.get(x.move_to_city_id) : undefined;
      if (city) {
        loc = { lat: city.lat, lng: city.lng, name: nameOf(city) };
        movedTo = { loc, slot: s };
        continue;
      }
      // Free slot with no drive: does its text happen in a far town?
      if (!loc) continue;
      const here = loc;
      const far = cities.filter((c) =>
        (x.activity.includes(c.name_ar) || x.activity.toLowerCase().includes(c.name_en.toLowerCase())) &&
        km(here, c) > NEAR_KM
      );
      if (far.length === 1) {
        const c = far[0];
        flagged.add(c.id);
        problems.push({
          day: d.day,
          issue: lang === "ar"
            ? `نشاط ${slotName(s)} في ${nameOf(c)}، لكن المسافر في ${here.name} على بعد ${km(here, c)} كم، ولا توجد فترة للانتقال.`
            : `The ${s} activity is in ${nameOf(c)}, but the traveler is at ${here.name}, ${km(here, c)} km away, with no drive slot.`,
        });
        fb.push(`Day ${d.day}: the ${s} activity happens in ${c.name_en} (${c.id}) but the traveler is at ${here.name} (${km(here, c)} km away). ` +
          `If this slot is the drive there, set its move_to_city_id to "${c.id}"; otherwise reorder the day so the activity happens where the traveler is.`);
      }
    }

    // The night must be where the day ends (or a drive slot must lead there).
    const nightCity = d.overnight_city_id ? cityById.get(d.overnight_city_id) : undefined;
    if (nightCity && loc && !flagged.has(nightCity.id) && km(loc, nightCity) > NEAR_KM) {
      const dist = km(loc, nightCity);
      problems.push({
        day: d.day,
        issue: lang === "ar"
          ? `ينتهي اليوم في ${loc.name} لكن المبيت في ${nameOf(nightCity)} على بعد ${dist} كم، ولا توجد فترة للانتقال.`
          : `The day ends at ${loc.name} but the night is in ${nameOf(nightCity)}, ${dist} km away, with no drive slot.`,
      });
      fb.push(`Day ${d.day}: the day ends at ${loc.name} but overnight_city_id is ${nightCity.id} (${dist} km away). ` +
        `Add a drive slot to it (move_to_city_id "${nightCity.id}") or set the overnight city to the town where the day ends.`);
    }
    if (nightCity) night = { lat: nightCity.lat, lng: nightCity.lng, name: nameOf(nightCity) };
    else if (loc) night = loc;
  }
  return { problems, feedback: fb.join("\n") };
}
