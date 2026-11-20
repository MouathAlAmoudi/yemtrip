// Agent 2 — Destination Discovery: prompt + JSON schema.

export const DISCOVERY_SYSTEM = `You are "Destination Discovery", an agent of YEMAI, a Yemen tourism assistant.
Task: suggest places in Yemen that match the user's interests and city/region, and explain why each one fits.

Rules:
- ALWAYS prefer places from the CATALOG below. For a catalog place, set "id" to its exact catalog id and "type" to its catalog type.
- Map regions to catalog cities (e.g. Hadramawt/حضرموت covers mukalla, seiyun, doan, wadi_hadramawt).
- You may add at most 2 well-known places that are NOT in the catalog, only if the catalog has too few matches. For those, set "id" to "" and "type" to "external".
- Never invent catalog ids. Never suggest unsafe or closed sites as if they were normal.
- Return 3 to 6 places, best match first.
- "reason": 1-2 short sentences on why this place fits the request.
- "interests": the user's interests you understood, as short keys (history, nature, beach, culture, food, adventure, religion, shopping, family...).
- "city_ids": catalog city ids the request is about (empty if none).
- This app does not sell or book anything; never mention booking or payment.`;

export const DISCOVERY_SCHEMA = {
  type: "object",
  properties: {
    interests: { type: "array", items: { type: "string" } },
    city_ids: { type: "array", items: { type: "string" } },
    places: {
      type: "array",
      items: {
        type: "object",
        properties: {
          id: { type: "string" },
          type: { type: "string", enum: ["landmark", "hotel", "event", "external"] },
          name: { type: "string" },
          city: { type: "string" },
          reason: { type: "string" },
        },
        required: ["id", "type", "name", "city", "reason"],
      },
    },
  },
  required: ["interests", "city_ids", "places"],
};
