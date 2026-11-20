// Loads our content (cities, landmarks, hotels, events) from the database
// so agents can prefer our places and return their ids.

export type PlaceType = "landmark" | "hotel" | "event";

export interface City {
  id: string;
  name_ar: string;
  name_en: string;
  lat: number;
  lng: number;
}

export interface Place {
  id: string;
  type: PlaceType;
  name_ar: string;
  name_en: string;
  city_id: string;
  category: string;
  interests: string[];
  description_ar: string;
  description_en: string;
  lat: number;
  lng: number;
  date_label_ar?: string | null;
  date_label_en?: string | null;
}

export interface Catalog {
  cities: City[];
  places: Place[];
  byId: Map<string, Place>;
}

const PLACE_COLS =
  "id,name_ar,name_en,city_id,category,interests,description_ar,description_en,lat,lng";

async function select<T>(table: string, cols: string): Promise<T[]> {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_ANON_KEY");
  if (!url || !key) throw new Error("SUPABASE_URL / SUPABASE_ANON_KEY missing");
  const res = await fetch(`${url}/rest/v1/${table}?select=${cols}`, {
    headers: { apikey: key, Authorization: `Bearer ${key}` },
  });
  if (!res.ok) throw new Error(`Catalog ${table}: ${res.status} ${await res.text()}`);
  return await res.json();
}

/** Places are keyed by id; ids are unique across the three tables. */
export async function loadCatalog(): Promise<Catalog> {
  const [cities, landmarks, hotels, events] = await Promise.all([
    select<City>("cities", "id,name_ar,name_en,lat,lng"),
    select<Omit<Place, "type">>("landmarks", PLACE_COLS),
    select<Omit<Place, "type">>("hotels", PLACE_COLS),
    select<Omit<Place, "type">>("events", `${PLACE_COLS},date_label_ar,date_label_en`),
  ]);
  const places: Place[] = [
    ...landmarks.map((p) => ({ ...p, type: "landmark" as const })),
    ...hotels.map((p) => ({ ...p, type: "hotel" as const })),
    ...events.map((p) => ({ ...p, type: "event" as const })),
  ];
  return { cities, places, byId: new Map(places.map((p) => [p.id, p])) };
}

/** Short text version of the catalog for prompts (keeps tokens low). */
export function catalogForPrompt(c: Catalog): string {
  const cities = c.cities.map((x) => `${x.id}: ${x.name_ar} / ${x.name_en}`).join("\n");
  const places = c.places
    .map((p) =>
      `${p.id} | ${p.type} | ${p.name_ar} / ${p.name_en} | city=${p.city_id} | ` +
      `${p.category} | ${p.interests.join(",")} | ${p.description_en.slice(0, 120)}`
    )
    .join("\n");
  return `CITIES (id: ar / en)\n${cities}\n\nPLACES (id | type | name | city | category | interests | about)\n${places}`;
}
