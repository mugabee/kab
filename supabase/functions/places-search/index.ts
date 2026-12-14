// places-search: finds places in Rwanda by name, for the map in the app.
//
// The app sends { query, lat?, lng? }; we ask Google Places API (New) "Text Search"
// and send back { places: [{ name, address, lat, lng }] }.
// The Google key lives only here, as the secret GOOGLE_PLACES_KEY (never in the app or Git).
// Only signed-in users can call this: we check their login with Supabase Auth first,
// so the app's public key alone can't be used to spend our Google quota.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

// Results stay inside Rwanda (a box around the country).
const RWANDA = {
  low: { latitude: -2.84, longitude: 28.86 },
  high: { latitude: -1.05, longitude: 30.9 },
};
const MAX_RESULTS = 6;

type GooglePlace = {
  displayName?: { text?: string };
  formattedAddress?: string;
  location?: { latitude: number; longitude: number };
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

/** True if the request comes from a signed-in KAB user (asks Supabase Auth who it is). */
async function signedIn(req: Request): Promise<boolean> {
  const auth = req.headers.get("Authorization") ?? "";
  const apikey = req.headers.get("apikey") ?? "";
  const url = Deno.env.get("SUPABASE_URL");
  if (!url || !auth.startsWith("Bearer ") || !apikey) return false;
  const who = await fetch(`${url}/auth/v1/user`, { headers: { Authorization: auth, apikey } });
  return who.ok;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "post_only" }, 405);
  if (!(await signedIn(req))) return json({ error: "sign_in_required" }, 401);

  const key = Deno.env.get("GOOGLE_PLACES_KEY");
  if (!key) return json({ error: "not_configured" }, 503);

  let body: { query?: unknown; lat?: unknown; lng?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ error: "bad_request" }, 400);
  }

  const query = String(body.query ?? "").trim().slice(0, 100);
  if (query.length < 2) return json({ places: [] });

  const response = await fetch("https://places.googleapis.com/v1/places:searchText", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-Goog-Api-Key": key,
      // Ask only for what we show: cheaper, and nothing else leaves Google.
      "X-Goog-FieldMask": "places.displayName,places.formattedAddress,places.location",
    },
    body: JSON.stringify({
      textQuery: query,
      regionCode: "RW",
      languageCode: "en",
      pageSize: MAX_RESULTS,
      locationRestriction: { rectangle: RWANDA },
    }),
  });

  if (!response.ok) {
    // The log shows Google's reason (for example "API not enabled"); the app gets a short error.
    console.error("Google Places error", response.status, await response.text());
    return json({ error: "places_failed" }, 502);
  }

  const data = (await response.json()) as { places?: GooglePlace[] };
  const places = (data.places ?? [])
    .filter((p) => p.location)
    .map((p) => ({
      name: p.displayName?.text ?? "",
      address: p.formattedAddress ?? "",
      lat: p.location!.latitude,
      lng: p.location!.longitude,
    }));
  return json({ places });
});
