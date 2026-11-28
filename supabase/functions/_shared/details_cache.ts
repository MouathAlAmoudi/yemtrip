// Cache of the Destination Expert's details for OUR places (table place_details).
// Server only: read and written with the service role key, which exists only in
// the Edge Function environment (never in the app). The table has RLS on and no
// grants for anon/authenticated.
//
// Safety: only details generated from database text (catalog name, city and
// description — no user message, no question) are ever written, so user text can
// never change what other users get. A row is used only if it is younger than
// DETAILS_MAX_AGE_DAYS and its source_hash still matches the place's current
// content and EXPERT_CACHE_VERSION; otherwise the Expert runs again and the row
// is replaced. Any cache failure just means "not cached" (the Expert runs).

import type { Catalog, Place } from "./catalog.ts";
import type { Lang } from "./lang.ts";

export const DETAILS_MAX_AGE_DAYS = 30;
/** Bump when the Expert prompt or output changes: every cached row is rebuilt. */
export const EXPERT_CACHE_VERSION = "1";

const DAY_MS = 86_400_000;
const TIMEOUT_MS = 3_000;

/** The details the Expert gives for one place (without id/name). */
export interface CachedDetails {
  history: string;
  nature: string;
  activities: string[];
  best_time: string;
  tip: string;
}

function env(): { url: string; key: string } | null {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  return url && key ? { url, key } : null;
}

const cap = (v: unknown, n: number) => (typeof v === "string" ? v.slice(0, n) : "");

/** Keeps only the expected fields, with length limits (the row is ≤ 8 KB). */
export function cleanDetails(d: Partial<CachedDetails> | null | undefined): CachedDetails {
  return {
    history: cap(d?.history, 1500),
    nature: cap(d?.nature, 1000),
    activities: (Array.isArray(d?.activities) ? d!.activities : [])
      .filter((x): x is string => typeof x === "string").slice(0, 8).map((x) => x.slice(0, 200)),
    best_time: cap(d?.best_time, 400),
    tip: cap(d?.tip, 400),
  };
}

/** True when the details have real content (an empty answer is never cached). */
export function hasContent(d: CachedDetails): boolean {
  return Boolean(d.history || d.nature || d.activities.length || d.best_time);
}

/** Hash of what the Expert was given for this place (+ prompt version and language). */
export async function sourceHash(p: Place, lang: Lang): Promise<string> {
  const text = JSON.stringify([
    EXPERT_CACHE_VERSION, lang, p.id, p.type, p.city_id, p.category,
    lang === "ar" ? p.name_ar : p.name_en,
    lang === "ar" ? p.description_ar : p.description_en,
  ]);
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text));
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, "0")).join("");
}

/** A cached row is usable when it is fresh and was made from the current content. */
export function isFresh(updatedAt: string, hash: string, currentHash: string, now = Date.now()): boolean {
  const t = Date.parse(updatedAt);
  return Number.isFinite(t) && now - t < DETAILS_MAX_AGE_DAYS * DAY_MS && hash === currentHash;
}

interface Row {
  place_id: string;
  details: Partial<CachedDetails>;
  source_hash: string;
  updated_at: string;
}

/** Fresh cached details for these catalog places (unknown ids are ignored). */
export async function readCachedDetails(
  catalog: Catalog,
  ids: string[],
  lang: Lang,
  now = Date.now(),
): Promise<Map<string, CachedDetails>> {
  const out = new Map<string, CachedDetails>();
  const e = env();
  const known = [...new Set(ids)].filter((id) => catalog.byId.has(id));
  if (!e || !known.length) return out;
  try {
    const list = known.map((id) => `"${id.replace(/["\\]/g, "")}"`).join(",");
    const res = await fetch(
      `${e.url}/rest/v1/place_details?select=place_id,details,source_hash,updated_at` +
        `&lang=eq.${lang}&place_id=in.(${encodeURIComponent(list)})`,
      { headers: { apikey: e.key, Authorization: `Bearer ${e.key}` }, signal: AbortSignal.timeout(TIMEOUT_MS) },
    );
    if (!res.ok) {
      await res.body?.cancel();
      console.warn(`details cache: read ${res.status}`);
      return out;
    }
    const rows: Row[] = await res.json();
    for (const r of rows) {
      const place = catalog.byId.get(r.place_id);
      if (!place) continue;
      if (!isFresh(r.updated_at, r.source_hash, await sourceHash(place, lang), now)) continue;
      const d = cleanDetails(r.details);
      if (hasContent(d)) out.set(r.place_id, d);
    }
  } catch (err) {
    console.warn(`details cache: read failed (${err instanceof Error ? err.name : "error"})`);
  }
  return out;
}

/** Saves (or replaces) details made from database text only. Returns the rows written. */
export async function writeCachedDetails(
  catalog: Catalog,
  lang: Lang,
  items: { id: string; details: CachedDetails }[],
): Promise<number> {
  const e = env();
  if (!e) return 0;
  const rows = [];
  for (const it of items) {
    const place = catalog.byId.get(it.id);
    const details = cleanDetails(it.details);
    if (!place || !hasContent(details)) continue;
    rows.push({ place_id: it.id, lang, details, source_hash: await sourceHash(place, lang) });
  }
  if (!rows.length) return 0;
  try {
    const res = await fetch(`${e.url}/rest/v1/place_details?on_conflict=place_id,lang`, {
      method: "POST",
      headers: {
        apikey: e.key,
        Authorization: `Bearer ${e.key}`,
        "Content-Type": "application/json",
        Prefer: "resolution=merge-duplicates,return=minimal",
      },
      body: JSON.stringify(rows),
      signal: AbortSignal.timeout(TIMEOUT_MS),
    });
    await res.body?.cancel();
    if (!res.ok) {
      console.warn(`details cache: write ${res.status}`);
      return 0;
    }
    return rows.length;
  } catch (err) {
    console.warn(`details cache: write failed (${err instanceof Error ? err.name : "error"})`);
    return 0;
  }
}

/** Keeps a background task alive after the response (Supabase Edge Runtime). */
export function inBackground(p: Promise<unknown>): void {
  // deno-lint-ignore no-explicit-any
  const rt = (globalThis as any).EdgeRuntime;
  if (rt?.waitUntil) rt.waitUntil(p);
}
