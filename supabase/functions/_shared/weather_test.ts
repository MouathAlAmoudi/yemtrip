// Run: npx deno test supabase/functions/_shared/weather_test.ts
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { type DayWeather, plannerWeather, type WeatherCache, weatherAreas } from "./weather.ts";

const day = (date: string, over: Partial<DayWeather> = {}): DayWeather => ({
  date, lat: 0, lng: 0, source: "forecast", data_date: date, elevation_m: 600, temp_max: 30,
  temp_min: 18, precipitation_mm: 0, rain_chance: 10, wind_max_kmh: 12, uv_max: 9,
  weather_code: 0, rainy: false, very_hot: false, ...over,
});

Deno.test("weatherAreas: one area per ~25 km, skips unknown locations, max 3", () => {
  const areas = weatherAreas([
    { name: "Seiyun Palace", lat: 15.944, lng: 48.792 },
    { name: "Wadi Hadramawt", lat: 15.95, lng: 48.8 }, // same area
    { name: "External", lat: null, lng: null },
    { name: "Bugshan", lat: 15.23, lng: 48.2 },
    { name: "Mukalla", lat: 14.54, lng: 49.12 },
    { name: "Socotra", lat: 12.5, lng: 53.8 },
  ]);
  assertEquals(areas.map((a) => a.name), ["Seiyun Palace", "Bugshan", "Mukalla"]);
});

Deno.test("plannerWeather: one line per date, flags rainy / very hot (from the cache)", async () => {
  const cache: WeatherCache = new Map();
  cache.set("2026-12-01|15.94|48.79", Promise.resolve(day("2026-12-01", { rainy: true, precipitation_mm: 12 })));
  cache.set("2026-12-02|15.94|48.79", Promise.resolve(day("2026-12-02", { very_hot: true, temp_max: 40 })));
  const text = await plannerWeather([{ name: "Seiyun", lat: 15.94, lng: 48.79 }], ["2026-12-01", "2026-12-02"], cache);
  const lines = text.split("\n");
  assertEquals(lines.length, 2);
  assertStringIncludes(lines[0], "2026-12-01: Seiyun area: max 30°C, rain 12 mm");
  assertStringIncludes(lines[0], "RAINY");
  assertStringIncludes(lines[1], "VERY HOT");
});

Deno.test("plannerWeather: nothing to fetch → empty; too slow → empty (never blocks planning)", async () => {
  assertEquals(await plannerWeather([], ["2026-12-01"], new Map()), "");
  const cache: WeatherCache = new Map();
  cache.set("2026-12-01|15.94|48.79", new Promise(() => {})); // never answers
  assertEquals(await plannerWeather([{ name: "Seiyun", lat: 15.94, lng: 48.79 }], ["2026-12-01"], cache, 50), "");
});
