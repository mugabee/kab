// send-push: sends one KAB notification to the person's phones through Firebase
// Cloud Messaging (FCM).
//
// The database calls it (trigger notifications_push, through pg_net) every time a new
// row is added to notifications, the same rows the bell in the app shows. It receives
// { notification_id } and:
//   1. reads the notification, the person's language and their phones (service role);
//   2. writes the sentence in Kinyarwanda or English, like the bell does;
//   3. sends it to each phone; phones Firebase no longer knows are removed.
//
// Safety:
// - Only KAB's database can call it: it sends the shared secret PUSH_SECRET
//   (kept in Supabase Vault as kab_push_secret). Anything else is refused.
//   (That is why JWT checking is off: the database has no user token.)
// - The Firebase service account (FCM_SERVICE_ACCOUNT, the JSON key) lives only in
//   Supabase secrets, never in the app or Git.
//
// Online, deploy it with: supabase functions deploy send-push --no-verify-jwt
import "jsr:@supabase/functions-js/edge-runtime.d.ts";

type Lang = "rw" | "en";
type Notification = {
  id: string;
  user_id: string;
  kind: string;
  ride_id: string | null; // some alerts are not about a ride
  actor_name: string | null;
  amount_rwf: number | null;
  rides?: { departure_at: string } | null;
};
type Device = { token: string; platform: string };
type ServiceAccount = { project_id: string; client_email: string; private_key: string };

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function env(name: string): string {
  return (Deno.env.get(name) ?? "").trim();
}

/** "3,100 RWF", like the app (money.dart). */
export function formatRwf(amount: number): string {
  return `${Math.trunc(amount).toLocaleString("en-US")} RWF`;
}

/** "07:30", the ride's departure time in Kigali. */
export function kigaliTime(iso: string): string {
  return new Intl.DateTimeFormat("en-GB", {
    timeZone: "Africa/Kigali",
    hour: "2-digit",
    minute: "2-digit",
  }).format(new Date(iso));
}

/** The sentence for a notification, the same as the bell's (app_en.arb / app_rw.arb). */
export function sentence(n: Notification, lang: Lang): string {
  const name = n.actor_name?.trim() || (lang === "rw" ? "Umuntu" : "Someone");
  const amount = formatRwf(n.amount_rwf ?? 0);
  const rw = lang === "rw";
  switch (n.kind) {
    case "rider_joined":
      return rw ? `${name} yinjiye mu rugendo rwawe` : `${name} joined your ride`;
    case "rider_left":
      return rw ? `${name} yavuye mu rugendo rwawe` : `${name} left your ride`;
    case "share_dropped":
      return rw
        ? `Igiciro cy'urugendo rwawe cyagabanutse kigera kuri ${amount}`
        : `Your travel cost dropped to ${amount}`;
    case "ride_cancelled":
      return rw ? "Umushoferi yahagaritse uru rugendo" : "The driver cancelled this ride";
    case "trip_started":
      return rw
        ? "Urugendo rwawe rwatangiye. Erekana PIN yawe ugeze mu modoka."
        : "Your trip has started. Show your PIN when you get in.";
    case "trip_ended":
      if ((n.amount_rwf ?? 0) > 0) {
        return rw
          ? `Wageze. Igiciro cy'urugendo rwawe ni ${amount}.`
          : `You have arrived. Your travel cost is ${amount}.`;
      }
      return rw
        ? "Wageze. Nta kwishyura mu gihe cy'igerageza."
        : "You have arrived. Nothing to pay during the beta.";
    case "sos":
      return rw ? `${name} yakanze SOS` : `${name} pressed SOS`;
    case "commission_due":
      return rw
        ? `Ufitiye KAB ${amount}. Yishyure kugira ngo ukomeze gushyiraho ingendo.`
        : `You owe KAB ${amount}. Pay it to keep posting rides.`;
    case "ride_requested":
      return rw ? `${name} arasaba kwinjira mu rugendo rwawe` : `${name} asks to join your ride`;
    case "request_accepted":
      return rw
        ? "Ubusabe bwawe bwemewe. PIN yawe iri mu Ngendo zanjye."
        : "Your request was accepted. Your PIN is in Your trips.";
    case "request_declined":
      return rw
        ? "Umushoferi ntashobora kugutwara kuri uru rugendo."
        : "The driver can't take you on this ride.";
    case "rider_paid":
      return rw ? `${name} avuga ko yakwishyuye ${amount}` : `${name} says they paid you ${amount}`;
    case "ride_alert":
      return rw
        ? `${name} yashyizeho urugendo ku nzira yawe (${amount} buri wese)`
        : `${name} posted a ride on your route (${amount} each)`;
    case "driver_approved":
      return rw
        ? "Wemejwe nk'umushoferi. Ubu ushobora gutanga ingendo."
        : "You are approved as a driver. You can now post rides.";
    case "driver_rejected":
      return rw
        ? "Ubusabe bwawe bwo kuba umushoferi bukeneye gukosorwa. Reba impamvu muri KAB."
        : "Your driver application needs changes. See the reason in KAB.";
    case "new_application":
      return rw ? `${name} arasaba kuba umushoferi` : `${name} applied to be a driver`;
    case "new_report":
      return rw ? "Hari raporo nshya yo gusuzuma" : "There is a new report to review";
    case "chat_message":
      return rw ? `${name} yanditse mu kiganiro cy'urugendo` : `${name} wrote in your ride's chat`;
    case "driver_reminder":
    case "rider_reminder": {
      const at = n.rides ? kigaliTime(n.rides.departure_at) : null;
      if (at == null) return rw ? "Urugendo rwawe ruri hafi" : "Your ride leaves soon";
      return rw ? `Urugendo rwawe ruhaguruka saa ${at}` : `Your ride leaves at ${at}`;
    }
    case "ride_not_started":
      return rw
        ? "Urugendo rwawe rwahagaritswe kuko umushoferi atarutangiye"
        : "Your ride was cancelled because the driver didn't start it";
    case "my_ride_not_started":
      return rw
        ? "Urugendo rwawe rwahagaritswe kuko rutatangiye. Abagenzi bawe babimenyeshejwe."
        : "Your ride was cancelled because it wasn't started. Your riders were told.";
    case "trip_not_ended":
      return rw
        ? "Urugendo rwawe rwarangiye? Rufungure ukande Soza urugendo."
        : "Is your trip over? Open it and tap End trip.";
    case "trip_auto_ended":
      return rw
        ? "KAB yasoje urugendo rwawe kuko rwari rugifunguye"
        : "KAB ended your trip because it was still open";
    default:
      return rw ? "Ufite amakuru mashya kuri KAB" : "You have a new notification on KAB";
  }
}

// --- The database, through the service role (bypasses RLS; server only) ---------------------
async function db(path: string, init: RequestInit = {}): Promise<Response> {
  const key = env("SUPABASE_SERVICE_ROLE_KEY");
  return await fetch(`${env("SUPABASE_URL")}/rest/v1/${path}`, {
    ...init,
    headers: { apikey: key, Authorization: `Bearer ${key}`, ...(init.headers ?? {}) },
  });
}

async function dbRows<T>(path: string): Promise<T[]> {
  const res = await db(path);
  if (!res.ok) throw new Error(`database ${res.status} ${(await res.text()).slice(0, 200)}`);
  return await res.json() as T[];
}

// --- Google sign-in for Firebase (OAuth 2.0 with the service account) ------------------------
let cachedToken: { value: string; expires: number } | null = null;

function base64url(data: Uint8Array | string): string {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : data;
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function googleAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.expires > now + 60) return cachedToken.value;

  const tokenUrl = env("GOOGLE_TOKEN_URL") || "https://oauth2.googleapis.com/token";
  const header = base64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(`${header}.${claims}`)),
  );
  const res = await fetch(tokenUrl, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${header}.${claims}.${base64url(signature)}`,
    }),
  });
  if (!res.ok) throw new Error(`google token ${res.status} ${(await res.text()).slice(0, 200)}`);
  const body = await res.json();
  cachedToken = { value: body.access_token, expires: now + Number(body.expires_in ?? 3600) };
  return cachedToken.value;
}

/** Constant-time comparison, so the secret can't be guessed letter by letter. */
function sameSecret(a: string, b: string): boolean {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  if (x.length !== y.length || x.length === 0) return false;
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "post_only" }, 405);

  const secret = env("PUSH_SECRET");
  const saJson = env("FCM_SERVICE_ACCOUNT");
  if (!secret || !saJson) return json({ error: "push_not_configured" }, 500);
  if (!sameSecret(req.headers.get("x-push-secret") ?? "", secret)) {
    return json({ error: "forbidden" }, 403);
  }

  let notificationId = "";
  try {
    notificationId = String((await req.json())?.notification_id ?? "");
  } catch {
    // handled below
  }
  if (!/^[0-9a-f-]{36}$/i.test(notificationId)) return json({ error: "bad_request" }, 400);

  try {
    // 1. The notification, the person's language and phones.
    const [n] = await dbRows<Notification>(
      `notifications?id=eq.${notificationId}&select=id,user_id,kind,ride_id,actor_name,amount_rwf,rides(departure_at)`,
    );
    if (!n) return json({ sent: 0, reason: "no_notification" });
    const [person] = await dbRows<{ language: string; deleted_at: string | null }>(
      `profiles?id=eq.${n.user_id}&select=language,deleted_at`,
    );
    if (!person || person.deleted_at) return json({ sent: 0, reason: "no_person" });
    const devices = await dbRows<Device>(`device_tokens?user_id=eq.${n.user_id}&select=token,platform`);
    if (devices.length === 0) return json({ sent: 0, reason: "no_devices" });

    // 2. The message, in the person's language.
    const lang: Lang = person.language === "en" ? "en" : "rw";
    const body = sentence(n, lang);

    // 3. Send it to each phone.
    const sa = JSON.parse(saJson) as ServiceAccount;
    const accessToken = await googleAccessToken(sa);
    const fcmUrl = env("FCM_API_URL") ||
      `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;
    let sent = 0;
    let removed = 0;
    for (const d of devices) {
      const res = await fetch(fcmUrl, {
        method: "POST",
        headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            token: d.token,
            notification: { title: "KAB", body },
            // The app uses these to open the right screen when the notification is tapped.
            data: { notification_id: n.id, kind: n.kind, ride_id: n.ride_id ?? "" },
            android: { priority: "HIGH", notification: { sound: "default" } },
            apns: { payload: { aps: { sound: "default" } } },
          },
        }),
        signal: AbortSignal.timeout(8000),
      });
      if (res.ok) {
        sent++;
        continue;
      }
      const reply = await res.text();
      // The phone uninstalled KAB or the token is no longer valid: forget it.
      if (res.status === 404 || /UNREGISTERED|registration-token-not-registered/.test(reply)) {
        await db(`device_tokens?token=eq.${encodeURIComponent(d.token)}`, { method: "DELETE" });
        removed++;
      } else {
        console.error("FCM error", res.status, reply.slice(0, 300));
      }
    }
    console.log(`push ${n.kind}: sent ${sent}, removed ${removed}`);
    return json({ sent, removed });
  } catch (e) {
    console.error("send-push failed", String(e).slice(0, 300));
    return json({ error: "push_failed" }, 502);
  }
});
