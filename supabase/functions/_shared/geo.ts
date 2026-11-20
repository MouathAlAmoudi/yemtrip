// Distance helpers for the Trip Planner (pure code, no AI).

export interface Point {
  id: string;
  lat: number;
  lng: number;
}

/** Straight-line distance in km (haversine). */
export function distanceKm(a: { lat: number; lng: number }, b: { lat: number; lng: number }): number {
  const rad = Math.PI / 180;
  const dLat = (b.lat - a.lat) * rad;
  const dLng = (b.lng - a.lng) * rad;
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(a.lat * rad) * Math.cos(b.lat * rad) * Math.sin(dLng / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(h));
}

/** Rough driving time: roads ≈ 1.3× straight line, ~50 km/h average in Yemen. */
export function travelMinutes(km: number): number {
  return Math.max(5, Math.round(((km * 1.3) / 50) * 60 / 5) * 5);
}

/**
 * Groups nearby points into at most `groups` clusters
 * (merge the two closest clusters until the count fits).
 */
export function clusterByDistance(points: Point[], groups: number): Point[][] {
  let clusters = points.map((p) => [p]);
  const center = (c: Point[]) => ({
    lat: c.reduce((s, p) => s + p.lat, 0) / c.length,
    lng: c.reduce((s, p) => s + p.lng, 0) / c.length,
  });
  while (clusters.length > Math.max(1, groups)) {
    let best = [0, 1], bestD = Infinity;
    for (let i = 0; i < clusters.length; i++) {
      for (let j = i + 1; j < clusters.length; j++) {
        const d = distanceKm(center(clusters[i]), center(clusters[j]));
        if (d < bestD) { bestD = d; best = [i, j]; }
      }
    }
    const [i, j] = best;
    clusters[i] = [...clusters[i], ...clusters[j]];
    clusters = clusters.filter((_, k) => k !== j);
  }
  return clusters;
}
