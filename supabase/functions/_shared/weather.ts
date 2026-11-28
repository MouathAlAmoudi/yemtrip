// Weather from Open-Meteo (free, no key).
// Forecast covers ~16 days ahead; later dates use the same dates last year
// as a typical-season reference.

export type WeatherSource = "forecast" | "last_year" | "none";

export interface DayWeather {
  date: string;
  lat: number;
  lng: number;
  source: WeatherSource;
  /** Date the numbers are from (last year's date when source = last_year). */
  data_date: string | null;
  elevation_m: number | null;
  temp_max: number | null;
  temp_min: number | null;
  precipitation_mm: number | null;
  rain_chance: number | null; // % (forecast only)
  wind_max_kmh: number | null;
  uv_max: number | null;
  weather_code: number | null;
  /** Simple flags computed in code. */
  rainy: boolean;
  very_hot: boolean;
}

const FORECAST_DAYS = 16;
const DAILY = "weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,wind_speed_10m_max";

function daysFromToday(date: string): number {
  const today = new Date(new Date().toISOString().slice(0, 10) + "T00:00:00Z").getTime();
  return Math.round((new Date(`${date}T00:00:00Z`).getTime() - today) / 86_400_000);
}

function minusOneYear(date: string): string {
  const d = new Date(`${date}T00:00:00Z`);
  d.setUTCFullYear(d.getUTCFullYear() - 1);
  return d.toISOString().slice(0, 10);
}

// deno-lint-ignore no-explicit-any
async function getJson(url: string): Promise<any> {
  const res = await fetch(url, { signal: AbortSignal.timeout(10_000) });
  if (!res.ok) throw new Error(`Open-Meteo ${res.status}: ${(await res.text()).slice(0, 200)}`);
  return await res.json();
}

/** WMO codes: rain 61–67, showers 80–82, thunderstorm 95–99. */
function isRainCode(c: number | null): boolean {
  return c != null && ((c >= 61 && c <= 67) || (c >= 80 && c <= 82) || c >= 95);
}

export type WeatherCache = Map<string, Promise<DayWeather>>;

/** Weather for one date at one location. Pass one cache per request. */
export function getDayWeather(
  date: string,
  lat: number,
  lng: number,
  cache: WeatherCache,
): Promise<DayWeather> {
  const key = `${date}|${lat.toFixed(2)}|${lng.toFixed(2)}`;
  if (!cache.has(key)) cache.set(key, fetchDayWeather(date, lat, lng));
  return cache.get(key)!;
}

async function fetchDayWeather(date: string, lat: number, lng: number): Promise<DayWeather> {
  const ahead = daysFromToday(date);
  const inForecast = ahead >= 0 && ahead < FORECAST_DAYS;
  const dataDate = inForecast ? date : minusOneYear(date);
  const loc = `latitude=${lat}&longitude=${lng}&timezone=auto&start_date=${dataDate}&end_date=${dataDate}`;
  const empty: DayWeather = {
    date, lat, lng, source: "none", data_date: null, elevation_m: null, temp_max: null,
    temp_min: null, precipitation_mm: null, rain_chance: null, wind_max_kmh: null,
    uv_max: null, weather_code: null, rainy: false, very_hot: false,
  };
  try {
    const data = inForecast
      ? await getJson(`https://api.open-meteo.com/v1/forecast?${loc}&daily=${DAILY},precipitation_probability_max,uv_index_max`)
      : await getJson(`https://archive-api.open-meteo.com/v1/archive?${loc}&daily=${DAILY}`);
    const d = data.daily ?? {};
    const v = (k: string) => (Array.isArray(d[k]) && d[k][0] != null ? Number(d[k][0]) : null);
    const w: DayWeather = {
      ...empty,
      source: inForecast ? "forecast" : "last_year",
      data_date: dataDate,
      elevation_m: data.elevation ?? null,
      temp_max: v("temperature_2m_max"),
      temp_min: v("temperature_2m_min"),
      precipitation_mm: v("precipitation_sum"),
      rain_chance: v("precipitation_probability_max"),
      wind_max_kmh: v("wind_speed_10m_max"),
      uv_max: v("uv_index_max"),
      weather_code: v("weather_code"),
    };
    w.rainy = (w.precipitation_mm ?? 0) >= 5 || (w.rain_chance ?? 0) >= 60 ||
      isRainCode(w.weather_code);
    w.very_hot = (w.temp_max ?? 0) >= 38;
    return w;
  } catch (e) {
    console.error("weather", e);
    return empty; // the agent then uses general seasonal knowledge
  }
}

/** One trip area for the planner's weather hint. */
export interface WeatherArea {
  name: string;
  lat: number;
  lng: number;
}

/**
 * Groups places into areas (~25 km) so the planner gets one forecast line per
 * area and date. Keeps at most [max] areas.
 */
export function weatherAreas(places: { name: string; lat: number | null; lng: number | null }[], max = 3): WeatherArea[] {
  const areas: WeatherArea[] = [];
  const seen = new Set<string>();
  for (const p of places) {
    if (p.lat == null || p.lng == null) continue;
    const key = `${Math.round(p.lat * 4)}|${Math.round(p.lng * 4)}`;
    if (seen.has(key)) continue;
    seen.add(key);
    areas.push({ name: p.name, lat: p.lat, lng: p.lng });
    if (areas.length >= max) break;
  }
  return areas;
}

function shortWeather(w: DayWeather): string {
  if (w.source === "none") return "no data";
  const rain = w.rain_chance != null ? `, ${w.rain_chance}% rain chance` : "";
  return `max ${w.temp_max}°C, rain ${w.precipitation_mm} mm${rain}` +
    `${w.rainy ? ", RAINY" : ""}${w.very_hot ? ", VERY HOT" : ""}`;
}

/**
 * Weather lines for the Trip Planner, fetched BEFORE planning so it can avoid
 * what the Visit Preparation reviewer would flag (rainy / very hot days).
 * Uses the request's cache (Visit Preparation reuses it). Never throws; gives
 * up after [timeoutMs] so planning is never delayed by Open-Meteo.
 */
export async function plannerWeather(
  areas: WeatherArea[],
  dates: string[],
  cache: WeatherCache,
  timeoutMs = 5_000,
): Promise<string> {
  if (!areas.length || !dates.length) return "";
  const work = Promise.all(dates.map(async (date) => {
    const parts = await Promise.all(areas.map(async (a) => `${a.name} area: ${shortWeather(await getDayWeather(date, a.lat, a.lng, cache))}`));
    return `- ${date}: ${parts.join("; ")}`;
  })).then((lines) => lines.join("\n"));
  let timer: ReturnType<typeof setTimeout> | undefined;
  const timeout = new Promise<string>((resolve) => { timer = setTimeout(() => resolve(""), timeoutMs); });
  try {
    return await Promise.race([work, timeout]);
  } catch {
    return "";
  } finally {
    clearTimeout(timer);
  }
}
