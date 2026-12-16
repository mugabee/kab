// trip-share: the page behind a rider's "Share trip" link, for family and friends.
//
// GET /functions/v1/trip-share?t=<token>&lang=en|rw
// Anyone with the link can open it (no KAB account needed), so this function is public
// (verify_jwt off in supabase/config.jsonc; deploy with --no-verify-jwt). The token is a
// 32-character random code: the link is the secret. It shows the driver's first name, the
// car, the plate, the route and the car's latest position, and nothing once the trip ends.
//
// Plain text, not HTML: on the free *.supabase.co domain Supabase serves Edge Function
// HTML as plain text anyway (HTML needs a custom domain). Plain text works on any phone;
// the person reloads the page to see the newest position.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

type SharedTrip = {
  driver_first_name: string | null;
  car_make_model: string;
  car_colour: string;
  car_plate: string;
  pickup_label: string;
  dropoff_label: string;
  departure_at: string;
  status: "scheduled" | "in_progress";
  lat: number | null;
  lng: number | null;
  location_at: string | null;
};

const TEXT = {
  en: {
    title: "KAB shared trip",
    gone: "This trip has ended or the link is not valid.",
    driver: "Driver",
    car: "Car",
    plate: "Plate",
    route: "Route",
    departs: "Leaves at",
    waiting: "The trip has not started yet.",
    onTheWay: "The trip is under way.",
    position: "Car's last position",
    noPosition: "The car's position is not available yet.",
    reload: "Reload this page to see the newest position.",
    emergency: "In an emergency, call 112.",
  },
  rw: {
    title: "Urugendo rwa KAB rwasangijwe",
    gone: "Uru rugendo rwarangiye cyangwa iyi link ntikora.",
    driver: "Umushoferi",
    car: "Imodoka",
    plate: "Purake",
    route: "Inzira",
    departs: "Igihe cyo kugenda",
    waiting: "Urugendo ntiruratangira.",
    onTheWay: "Urugendo rurakomeje.",
    position: "Aho imodoka iheruka kuba",
    noPosition: "Aho imodoka iri ntiharaboneka.",
    reload: "Ongera ufungure iyi paji urebe aho igeze ubu.",
    emergency: "Mu gihe cy'ibyago, hamagara 112.",
  },
};

function text(body: string, status = 200): Response {
  return new Response(body, {
    status,
    headers: {
      "Content-Type": "text/plain; charset=utf-8",
      "Cache-Control": "no-store", // always the newest position
      "X-Robots-Tag": "noindex", // keep links out of search engines
    },
  });
}

/** "16/12/2026 21:59" in Kigali time. */
function kigaliTime(iso: string): string {
  const parts = new Intl.DateTimeFormat("en-GB", {
    timeZone: "Africa/Kigali",
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).format(new Date(iso));
  return parts.replace(",", "");
}

Deno.serve(async (req) => {
  if (req.method !== "GET") return text("GET only", 405);
  const params = new URL(req.url).searchParams;
  const t = params.get("lang") === "rw" ? TEXT.rw : TEXT.en;
  const token = params.get("t") ?? "";
  if (!/^[0-9a-f]{32}$/.test(token)) return text(`${t.title}\n\n${t.gone}\n`, 404);

  // shared_trip() can only be called with the service role key, which Supabase gives this
  // function automatically. It never leaves the server.
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) return text("Not configured", 503);
  const response = await fetch(`${url}/rest/v1/rpc/shared_trip`, {
    method: "POST",
    headers: { "Content-Type": "application/json", apikey: key, Authorization: `Bearer ${key}` },
    body: JSON.stringify({ token }),
  });
  if (!response.ok) {
    console.error("shared_trip failed", response.status, await response.text());
    return text("Please try again in a moment.", 502);
  }
  const rows = (await response.json()) as SharedTrip[];
  const trip = rows[0];
  if (!trip) return text(`${t.title}\n\n${t.gone}\n`, 404);

  const lines = [
    t.title,
    "",
    `${t.driver}: ${trip.driver_first_name ?? ""}`,
    `${t.car}: ${trip.car_make_model}, ${trip.car_colour}`,
    `${t.plate}: ${trip.car_plate}`,
    `${t.route}: ${trip.pickup_label} → ${trip.dropoff_label}`,
    `${t.departs}: ${kigaliTime(trip.departure_at)}`,
    "",
    trip.status === "in_progress" ? t.onTheWay : t.waiting,
  ];
  if (trip.lat !== null && trip.lng !== null && trip.location_at) {
    lines.push(
      `${t.position} (${kigaliTime(trip.location_at)}):`,
      `https://www.google.com/maps/search/?api=1&query=${trip.lat},${trip.lng}`,
    );
  } else if (trip.status === "in_progress") {
    lines.push(t.noPosition);
  }
  lines.push("", t.reload, t.emergency);
  return text(lines.join("\n") + "\n");
});
