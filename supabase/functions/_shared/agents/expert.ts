// Agent 3 — Destination Expert.

import { callGeminiJson } from "../gemini.ts";
import { Catalog } from "../catalog.ts";
import { Lang, langRule } from "../lang.ts";
import { EXPERT_SCHEMA, EXPERT_SYSTEM } from "../prompts/expert.ts";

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
