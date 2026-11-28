// Agent 3 — Destination Expert.

import { callGeminiJson } from "../gemini.ts";
import { Catalog } from "../catalog.ts";
import { Lang, langRule } from "../lang.ts";
import { EXPERT_SCHEMA, EXPERT_SYSTEM } from "../prompts/expert.ts";
import { inBackground, readCachedDetails, writeCachedDetails } from "../details_cache.ts";

export interface ExpertInput {
  lang: Lang;
  places: { id: string | null; name: string; city: string }[];
  /** Optional user question (general or about these places); answered in `answer`. */
  question?: string;
}

export interface PlaceDetails {
  id: string | null;
  name: string;
  history: string;
  nature: string;
  activities: string[];
  best_time: string;
  tip: string;
}

export interface ExpertOutput {
  places: PlaceDetails[];
  /** Direct answer to `question` (empty when no question was given). */
  answer: string;
  /** Next questions for the user (only with a question). */
  follow_ups: string[];
  /** How many places came from the details cache (no Gemini call for them). */
  cached?: number;
}

const CHUNK = 2; // places per Gemini call; the calls run in parallel

type ExpertPlace = ExpertInput["places"][number];

async function callExpert(
  places: ExpertPlace[],
  question: string,
  input: ExpertInput,
  catalog: Catalog,
): Promise<ExpertOutput> {
  const list = places.map((p, i) => {
    const db = p.id ? catalog.byId.get(p.id) : undefined;
    const about = db ? (input.lang === "ar" ? db.description_ar : db.description_en) : "";
    return `${i + 1}. id="${p.id ?? ""}" | ${p.name} | ${p.city}` +
      (db ? ` | type=${db.type} | category=${db.category}${about ? ` | database description: ${about}` : ""}` : " | not in database");
  }).join("\n");
  const raw = await callGeminiJson<ExpertOutput>(
    (places.length ? `PLACES:\n${list}` : "PLACES: none") + (question ? `\n\nQUESTION:\n${question}` : ""),
    { system: `${EXPERT_SYSTEM}\n- ${langRule(input.lang)}`, schema: EXPERT_SCHEMA, temperature: 0.3 },
  );
  // Keep ids as sent (the model may echo "" for external places).
  return {
    answer: question ? raw.answer ?? "" : "",
    follow_ups: question ? (raw.follow_ups ?? []).slice(0, 3) : [],
    places: places.map((p, i) => {
      const d = raw.places?.find((x) => x.id && x.id === p.id) ?? raw.places?.[i];
      return {
        id: p.id,
        name: p.name,
        history: d?.history ?? "",
        nature: d?.nature ?? "",
        activities: d?.activities ?? [],
        best_time: d?.best_time ?? "",
        tip: d?.tip ?? "",
      };
    }),
  };
}

const emptyDetails = (p: ExpertPlace): PlaceDetails =>
  ({ id: p.id, name: p.name, history: "", nature: "", activities: [], best_time: "", tip: "" });

/**
 * Details for every place, CHUNK places per Gemini call, all calls in parallel
 * (one slow call no longer holds the others). The question gets its own call
 * together with the first chunk. A failed chunk leaves its places without
 * details; the step fails only if every call failed.
 */
export async function runExpert(input: ExpertInput, catalog: Catalog): Promise<ExpertOutput> {
  const question = input.question?.trim() ?? "";
  if (input.places.length === 0 && !question) return { places: [], answer: "", follow_ups: [] };
  // No question (trips, suggestions): our places come from the 30-day cache.
  if (!question) return runExpertCached(input, catalog);

  const chunks: ExpertPlace[][] = [];
  for (let i = 0; i < input.places.length; i += CHUNK) chunks.push(input.places.slice(i, i + CHUNK));
  if (chunks.length === 0) chunks.push([]);

  const results = await Promise.allSettled(
    chunks.map((c, i) => callExpert(c, i === 0 ? question : "", input, catalog)),
  );
  if (results.every((r) => r.status === "rejected")) throw (results[0] as PromiseRejectedResult).reason;

  const failed = results.filter((r) => r.status === "rejected").length;
  if (failed) console.warn(`expert: ${failed}/${results.length} calls failed; those places have no details`);
  const first = results[0];
  return {
    answer: first.status === "fulfilled" ? first.value.answer : "",
    follow_ups: first.status === "fulfilled" ? first.value.follow_ups : [],
    places: results.flatMap((r, i) => r.status === "fulfilled" ? r.value.places : chunks[i].map(emptyDetails)),
  };
}

/**
 * Details without a question: our places are read from the cache (table
 * place_details); only the missing / stale ones go to Gemini. Those calls are
 * built from the catalog's own name and city (never the user's message or the
 * Discovery wording), so what gets cached comes from database text only.
 * External places (not in our database) always go to Gemini and are never cached.
 */
async function runExpertCached(input: ExpertInput, catalog: Catalog): Promise<ExpertOutput> {
  const { lang } = input;
  const ids = input.places.map((p) => p.id).filter((id): id is string => Boolean(id && catalog.byId.has(id)));
  const cached = await readCachedDetails(catalog, ids, lang);
  const cityName = (id: string) => {
    const c = catalog.cities.find((x) => x.id === id);
    return c ? (lang === "ar" ? c.name_ar : c.name_en) : "";
  };
  const missing: ExpertPlace[] = input.places
    .filter((p) => !(p.id && cached.has(p.id)))
    .map((p) => {
      const db = p.id ? catalog.byId.get(p.id) : undefined;
      return db ? { id: db.id, name: lang === "ar" ? db.name_ar : db.name_en, city: cityName(db.city_id) } : p;
    });

  const chunks: ExpertPlace[][] = [];
  for (let i = 0; i < missing.length; i += CHUNK) chunks.push(missing.slice(i, i + CHUNK));
  const results = await Promise.allSettled(chunks.map((c) => callExpert(c, "", input, catalog)));
  if (results.length && results.every((r) => r.status === "rejected")) {
    // Nothing new; still return what the cache had (the step fails only if there is nothing at all).
    if (!cached.size) throw (results[0] as PromiseRejectedResult).reason;
    console.warn("expert: all calls failed; using cached details only");
  }
  const fresh = new Map<string, PlaceDetails>();
  const external: PlaceDetails[] = [];
  results.forEach((r, i) => {
    if (r.status !== "fulfilled") return;
    r.value.places.forEach((d, j) => {
      const id = chunks[i][j]?.id;
      if (id && catalog.byId.has(id)) fresh.set(id, d);
      else external.push({ ...d, name: chunks[i][j]?.name ?? d.name });
    });
  });
  if (fresh.size) {
    inBackground(writeCachedDetails(catalog, lang, [...fresh].map(([id, details]) => ({ id, details }))));
  }

  let ext = 0;
  const places = input.places.map((p) => {
    const hit = p.id ? cached.get(p.id) ?? fresh.get(p.id) : undefined;
    if (hit) return { id: p.id, name: p.name, ...hit, activities: [...hit.activities] } as PlaceDetails;
    if (!p.id || !catalog.byId.has(p.id)) {
      const d = external[ext++];
      if (d) return { ...d, id: p.id, name: p.name };
    }
    return emptyDetails(p);
  });
  if (cached.size) console.log(`expert: ${cached.size}/${ids.length} places from cache`);
  return { places, answer: "", follow_ups: [], cached: cached.size };
}
