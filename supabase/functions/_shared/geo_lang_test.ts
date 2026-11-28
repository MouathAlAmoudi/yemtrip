// Run: npx deno test --allow-env supabase/functions/_shared/geo_lang_test.ts
import { assert, assertAlmostEquals, assertEquals } from "jsr:@std/assert@1";
import { clusterByDistance, distanceKm, travelMinutes } from "./geo.ts";
import { detectLang, langRule } from "./lang.ts";
import { isSmallTalk } from "./agents/orchestrator.ts";

const mukalla = { lat: 14.5425, lng: 49.1242 };
const seiyun = { lat: 15.94408, lng: 48.79258 };

Deno.test("distanceKm: zero for the same point, ~160 km Mukalla → Seiyun, symmetric", () => {
  assertEquals(distanceKm(mukalla, mukalla), 0);
  const d = distanceKm(mukalla, seiyun);
  assertAlmostEquals(d, 159, 5);
  assertAlmostEquals(distanceKm(seiyun, mukalla), d, 1e-9);
});

Deno.test("travelMinutes: 1.3× road at 50 km/h, rounded to 5, at least 5", () => {
  assertEquals(travelMinutes(0), 5);
  assertEquals(travelMinutes(50), 80); // 65 km road → 78 min → 80
  assertEquals(travelMinutes(100) % 5, 0);
});

Deno.test("clusterByDistance: near points stay together, count never above groups", () => {
  const pts = [
    { id: "a", ...mukalla }, { id: "b", lat: mukalla.lat + 0.05, lng: mukalla.lng },
    { id: "c", ...seiyun }, { id: "d", lat: seiyun.lat + 0.05, lng: seiyun.lng },
  ];
  const two = clusterByDistance(pts, 2).map((c) => c.map((p) => p.id).sort().join(""));
  assertEquals(two.sort(), ["ab", "cd"]);
  assertEquals(clusterByDistance(pts, 1).length, 1);
  assertEquals(clusterByDistance(pts, 0).length, 1);
  assertEquals(clusterByDistance(pts, 9).length, 4);
  assertEquals(clusterByDistance([], 3), []);
});

Deno.test("detectLang: Arabic by default, English when mostly Latin letters", () => {
  assertEquals(detectLang("أريد رحلة إلى عدن"), "ar");
  assertEquals(detectLang("Plan a trip to Aden"), "en");
  assertEquals(detectLang("رحلة 3 days"), "ar");
  assertEquals(detectLang(""), "ar");
  assert(langRule("ar").includes("Modern Standard Arabic"));
  assert(langRule("en").includes("English"));
});

Deno.test("isSmallTalk: greetings and thanks only (≤ 6 words)", () => {
  for (const m of ["مرحبا", "السلام عليكم", "شكرًا جزيلًا!", "hi there", "Thank you", "صباح الخير يا صديقي"]) {
    assert(isSmallTalk(m), m);
  }
  for (const m of ["", "مرحبا، أريد رحلة إلى عدن", "hi, plan a trip", "ما أهم المعالم في المكلا؟", "hello hello hello hello hello hello hello"]) {
    assert(!isSmallTalk(m), m);
  }
});
