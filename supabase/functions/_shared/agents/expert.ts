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
}

export async function runExpert(input: ExpertInput, catalog: Catalog): Promise<ExpertOutput> {
  const question = input.question?.trim() ?? "";
  if (input.places.length === 0 && !question) return { places: [], answer: "" };

  const list = input.places.map((p, i) => {
    const db = p.id ? catalog.byId.get(p.id) : undefined;
    const about = db ? (input.lang === "ar" ? db.description_ar : db.description_en) : "";
    return `${i + 1}. id="${p.id ?? ""}" | ${p.name} | ${p.city}` +
      (db ? ` | type=${db.type} | category=${db.category}${about ? ` | database description: ${about}` : ""}` : " | not in database");
  }).join("\n");

  const raw = await callGeminiJson<ExpertOutput>(`PLACES:\n${list}`, {
    system: `${EXPERT_SYSTEM}\n- ${langRule(input.lang)}`,
    schema: EXPERT_SCHEMA,
    temperature: 0.3,
  });

  // Keep ids as sent (the model may echo "" for external places).
  return {
    answer: question ? raw.answer ?? "" : "",
    places: input.places.map((p, i) => {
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
