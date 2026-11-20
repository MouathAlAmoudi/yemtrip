// Agent 2 — Destination Discovery.

import { callGeminiJson } from "../gemini.ts";
import { Catalog, catalogForPrompt, PlaceType } from "../catalog.ts";
import { Lang, langRule } from "../lang.ts";
import { DISCOVERY_SCHEMA, DISCOVERY_SYSTEM } from "../prompts/discovery.ts";

export interface DiscoveryInput {
  message: string;
  lang: Lang;
}

export interface DiscoveredPlace {
  /** Catalog id, or null for a place not in our database. */
  id: string | null;
  type: PlaceType | "external";
  name: string;
  city: string;
  city_id: string | null;
  reason: string;
  from_db: boolean;
  lat: number | null;
  lng: number | null;
}

export interface DiscoveryOutput {
  interests: string[];
  city_ids: string[];
  places: DiscoveredPlace[];
}

interface RawOutput {
  interests: string[];
  city_ids: string[];
  places: { id: string; type: string; name: string; city: string; reason: string }[];
}

export async function runDiscovery(
  input: DiscoveryInput,
  catalog: Catalog,
): Promise<DiscoveryOutput> {
  const raw = await callGeminiJson<RawOutput>(
    `${catalogForPrompt(catalog)}\n\nUSER REQUEST:\n${input.message}`,
    { system: `${DISCOVERY_SYSTEM}\n- ${langRule(input.lang)}`, schema: DISCOVERY_SCHEMA, temperature: 0.4 },
  );

  // Trust only ids that really exist in our database.
  const seen = new Set<string>();
  const places: DiscoveredPlace[] = [];
  for (const p of raw.places ?? []) {
    const db = p.id ? catalog.byId.get(p.id) : undefined;
    if (db) {
      if (seen.has(db.id)) continue;
      seen.add(db.id);
      places.push({
        id: db.id,
        type: db.type,
        name: input.lang === "ar" ? db.name_ar : db.name_en,
        city: p.city,
        city_id: db.city_id,
        reason: p.reason,
        from_db: true,
        lat: db.lat,
        lng: db.lng,
      });
    } else {
      places.push({
        id: null, type: "external", name: p.name, city: p.city, city_id: null,
        reason: p.reason, from_db: false, lat: null, lng: null,
      });
    }
  }
  const cityIds = new Set(catalog.cities.map((c) => c.id));
  return {
    interests: raw.interests ?? [],
    city_ids: (raw.city_ids ?? []).filter((id) => cityIds.has(id)),
    places: places.slice(0, 6),
  };
}
