// Run: npx deno test --allow-env supabase/functions/_shared/details_cache_test.ts
import { assert, assertEquals } from "jsr:@std/assert@1";
import type { Catalog, Place } from "./catalog.ts";
import {
  cleanDetails,
  DETAILS_MAX_AGE_DAYS,
  hasContent,
  isFresh,
  readCachedDetails,
  sourceHash,
  writeCachedDetails,
} from "./details_cache.ts";

const shibam: Place = {
  id: "shibam", type: "landmark", name_ar: "شبام", name_en: "Shibam", city_id: "seiyun",
  category: "history", interests: ["history"], description_ar: "مدينة الطين", description_en: "Mud city",
  lat: 15.92, lng: 48.63,
};
const catalog: Catalog = { cities: [], places: [shibam], byId: new Map([["shibam", shibam]]) };
const details = { history: "تاريخ", nature: "", activities: ["جولة"], best_time: "الشتاء", tip: "" };
const DAY = 86_400_000;

Deno.test("cleanDetails keeps only the expected fields, with limits", () => {
  const d = cleanDetails({ history: "x".repeat(5000), activities: ["a", 3 as unknown as string, "b"], evil: "?" } as never);
  assertEquals(d.history.length, 1500);
  assertEquals(d.activities, ["a", "b"]);
  assertEquals(Object.keys(d).sort(), ["activities", "best_time", "history", "nature", "tip"]);
  assertEquals(hasContent(cleanDetails({})), false);
});

Deno.test("a row is fresh for 30 days and only for the same content", async () => {
  const now = Date.parse("2026-12-31T00:00:00Z");
  const h = await sourceHash(shibam, "ar");
  assert(isFresh(new Date(now - (DETAILS_MAX_AGE_DAYS - 1) * DAY).toISOString(), h, h, now));
  assert(!isFresh(new Date(now - (DETAILS_MAX_AGE_DAYS + 1) * DAY).toISOString(), h, h, now)); // refresh after 30 days
  assert(!isFresh(new Date(now).toISOString(), "old", h, now)); // content changed
  // The hash changes with the description and the language.
  assert(h !== await sourceHash({ ...shibam, description_ar: "وصف جديد" }, "ar"));
  assert(h !== await sourceHash(shibam, "en"));
});

Deno.test("read: uses fresh rows, ignores stale / changed / unknown ones; no key → nothing", async () => {
  const realFetch = globalThis.fetch;
  Deno.env.delete("SUPABASE_SERVICE_ROLE_KEY");
  assertEquals((await readCachedDetails(catalog, ["shibam"], "ar")).size, 0);

  Deno.env.set("SUPABASE_URL", "https://example.supabase.co");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "test-key");
  const now = Date.parse("2026-12-31T00:00:00Z");
  const h = await sourceHash(shibam, "ar");
  let rows = [{ place_id: "shibam", details, source_hash: h, updated_at: new Date(now - DAY).toISOString() }];
  let url = "";
  globalThis.fetch = ((u: string) => {
    url = u;
    return Promise.resolve(new Response(JSON.stringify(rows), { status: 200 }));
  }) as typeof fetch;
  try {
    const hit = await readCachedDetails(catalog, ["shibam", "not_ours"], "ar", now);
    assertEquals(hit.get("shibam")?.best_time, "الشتاء");
    assert(url.includes("lang=eq.ar") && !url.includes("not_ours"));

    rows = [{ ...rows[0], updated_at: new Date(now - 31 * DAY).toISOString() }];
    assertEquals((await readCachedDetails(catalog, ["shibam"], "ar", now)).size, 0);
    rows = [{ ...rows[0], updated_at: new Date(now).toISOString(), source_hash: "old" }];
    assertEquals((await readCachedDetails(catalog, ["shibam"], "ar", now)).size, 0);
  } finally {
    globalThis.fetch = realFetch;
  }
});

Deno.test("write: only our places with content, as an upsert", async () => {
  const realFetch = globalThis.fetch;
  Deno.env.set("SUPABASE_URL", "https://example.supabase.co");
  Deno.env.set("SUPABASE_SERVICE_ROLE_KEY", "test-key");
  let body: { place_id: string }[] = [];
  let prefer = "";
  globalThis.fetch = ((_u: string, init: RequestInit) => {
    body = JSON.parse(String(init.body));
    prefer = new Headers(init.headers).get("Prefer") ?? "";
    return Promise.resolve(new Response(null, { status: 201 }));
  }) as typeof fetch;
  try {
    const n = await writeCachedDetails(catalog, "ar", [
      { id: "shibam", details },
      { id: "external", details },
      { id: "shibam", details: cleanDetails({}) },
    ]);
    assertEquals(n, 1);
    assertEquals(body.map((r) => r.place_id), ["shibam"]);
    assert(prefer.includes("merge-duplicates"));
  } finally {
    globalThis.fetch = realFetch;
  }
});
