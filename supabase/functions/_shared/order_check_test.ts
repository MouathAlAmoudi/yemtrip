// Run: npx deno test --allow-env supabase/functions/_shared/order_check_test.ts
import { assert, assertEquals } from "jsr:@std/assert@1";
import type { City } from "./catalog.ts";
import { checkPlanOrder } from "./agents/order_check.ts";
import type { PlanDay, PlanSlot, TripPlan } from "./agents/planner.ts";

const cities: City[] = [
  { id: "seiyun", name_ar: "سيئون", name_en: "Seiyun", lat: 15.94408, lng: 48.79258 },
  { id: "mukalla", name_ar: "المكلا", name_en: "Mukalla", lat: 14.5425, lng: 49.1242 },
];

const slot = (o: Partial<PlanSlot> = {}): PlanSlot => ({
  place_id: null, place_name: null, activity: "راحة", lat: null, lng: null, distance_km: null,
  travel_minutes: null, from_previous_day: false, move_to_city_id: null, move_to_city_name: null, ...o,
});
const place = (id: string, lat: number, lng: number) => slot({ place_id: id, place_name: id, lat, lng, activity: "زيارة" });
const drive = (cityId: string) => slot({ move_to_city_id: cityId, activity: "الانتقال" });
const day = (n: number, night: string | null, m: PlanSlot, a: PlanSlot, e: PlanSlot): PlanDay => ({
  day: n, date: "", title: "", reason: "", overnight_city_id: night, overnight_city_name: null, morning: m, afternoon: a, evening: e,
});
const plan = (...days: PlanDay[]): TripPlan => ({ summary: "", changes: "", removed: [], days });

const shibam = place("shibam", 15.9266, 48.6266); // near Seiyun
const ghuwaizi = place("ghuwaizi", 14.5530, 49.1240); // in Mukalla

Deno.test("a sensible order has no problem", () => {
  const r = checkPlanOrder(plan(
    day(1, "seiyun", shibam, slot(), slot()),
    day(2, "mukalla", drive("mukalla"), ghuwaizi, slot()),
  ), cities, "ar");
  assertEquals(r.problems, []);
  assertEquals(r.feedback, "");
});

Deno.test("a place far from the town just driven to is flagged", () => {
  const r = checkPlanOrder(plan(day(1, "seiyun", drive("mukalla"), shibam, slot())), cities, "en");
  assertEquals(r.problems.length, 1);
  assertEquals(r.problems[0].day, 1);
  assert(r.feedback.includes("BEFORE the drive"));
});

Deno.test("a night city far from where the day ends is flagged", () => {
  const r = checkPlanOrder(plan(day(1, "mukalla", shibam, slot(), slot())), cities, "ar");
  assertEquals(r.problems.length, 1);
  assert(r.feedback.includes('move_to_city_id "mukalla"'));
});

Deno.test("a free slot naming one far town with no drive is flagged once", () => {
  const r = checkPlanOrder(
    plan(day(1, "mukalla", shibam, slot({ activity: "جولة في المكلا" }), slot())),
    cities,
    "ar",
  );
  // Only the activity problem: the night problem for the same town is not repeated.
  assertEquals(r.problems.length, 1);
  assert(r.problems[0].issue.includes("المكلا"));
});
