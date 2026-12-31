'use strict';

/**
 * Turns a street address into latitude / longitude with OpenStreetMap's free Nominatim service.
 * Nominatim asks every app to send a real User-Agent and to stay under 1 request per second.
 * We only call it when a profile address changes, and we store the result, so we stay far below that.
 * Set GEOCODER_USER_AGENT to something that identifies your team (name + email or website).
 */
class GeocodeError extends Error {}

function createGeocoder({
  fetchImpl = globalThis.fetch,
  baseUrl = process.env.GEOCODER_URL || 'https://nominatim.openstreetmap.org/search',
  userAgent = process.env.GEOCODER_USER_AGENT || 'SapuHabis/1.0 (student project)',
  country = process.env.GEOCODER_COUNTRY || 'my', // restrict results to Malaysia; set to '' for anywhere
  timeoutMs = 8000,
} = {}) {
  /** Returns { lat, lng, label } or null when the address cannot be found. Throws GeocodeError if the service is down. */
  return async function geocode(address) {
    const url = new URL(baseUrl);
    url.searchParams.set('q', address);
    url.searchParams.set('format', 'jsonv2');
    url.searchParams.set('limit', '1');
    if (country) url.searchParams.set('countrycodes', country);

    let res;
    try {
      res = await fetchImpl(url, {
        headers: { 'User-Agent': userAgent, Accept: 'application/json' },
        signal: AbortSignal.timeout(timeoutMs),
      });
    } catch {
      throw new GeocodeError('Address lookup is not reachable');
    }
    if (!res.ok) throw new GeocodeError(`Address lookup failed (${res.status})`);

    let rows;
    try {
      rows = await res.json();
    } catch {
      throw new GeocodeError('Address lookup returned something unreadable');
    }
    const hit = Array.isArray(rows) ? rows[0] : null;
    const lat = Number(hit?.lat);
    const lng = Number(hit?.lon);
    if (!hit || !Number.isFinite(lat) || !Number.isFinite(lng)) return null;
    return { lat, lng, label: String(hit.display_name || address).slice(0, 250) };
  };
}

module.exports = { createGeocoder, GeocodeError };
