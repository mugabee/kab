// send-sms: sends KAB's sign-in codes by SMS, through one or more SMS providers.
//
// Supabase Auth calls this function (its "Send SMS hook") instead of sending the SMS
// itself, whenever someone signs in with a phone or adds a phone to their account.
// It receives { user: { phone }, sms: { otp } } and asks an SMS provider to send the code.
//
// Two providers, tried in order (SMS_PROVIDERS, default "africastalking,pindo"):
// - A provider is used only when its keys are saved; one without keys is skipped.
//   So a slot can wait empty until that provider's account is ready.
// - If one fails (no credit, account not active, network error, too slow), the next
//   one sends the code at once. The log says which provider sent it.
// - Africa's Talking's free "sandbox" only reaches its simulator, never a real phone,
//   so it is skipped as soon as a real provider is set up.
//
// Safety:
// - Only Supabase Auth can call it: every request carries a signature made with the
//   secret SEND_SMS_HOOK_SECRET, and anything without a valid signature is refused.
//   (That is why JWT checking is off: hooks run before anyone is signed in.)
// - Only Rwandan numbers (+250) get an SMS, so nobody can make KAB pay for texts abroad.
// - Keys live only in Supabase secrets, never in the app or Git:
//   AT_USERNAME, AT_API_KEY, AT_SENDER_ID (optional), PINDO_TOKEN, PINDO_SENDER.
//
// Online, deploy it with: supabase functions deploy send-sms --no-verify-jwt
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { Webhook } from "https://esm.sh/standardwebhooks@1.0.0";

// Numbers we send to. Rwanda only for now (MTN and Airtel).
const ALLOWED_PREFIXES = ["250"];

// Supabase gives the whole hook about 5 seconds; we stop trying a bit before that.
const TOTAL_BUDGET_MS = 4500;
// The longest we wait for one provider, so a slow one leaves time for the next.
const PER_PROVIDER_MS = 3000;

// Africa's Talking answers each number with a status code; these mean it was accepted.
// 100 Processed, 101 Sent, 102 Queued.
const AT_OK = new Set([100, 101, 102]);

type HookEvent = {
  user?: { phone?: string; new_phone?: string };
  sms?: { otp?: string; phone?: string };
};
type AtRecipient = { statusCode?: number; status?: string; number?: string };

/** One SMS provider: its name, whether its keys are saved, and how it sends. */
type Provider = {
  name: string;
  ready: boolean;
  isTestOnly: boolean;
  send: (to: string, text: string, timeoutMs: number) => Promise<void>;
};

// Every answer must be JSON, or Supabase Auth reports an internal error.
function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function fail(status: number, message: string): Response {
  return json({ error: { http_code: status, message } }, status);
}

/** "250788123456" or "+250788123456" -> "+250788123456"; null if it isn't an allowed number. */
export function toE164(phone: string | undefined): string | null {
  const digits = (phone ?? "").replace(/\D/g, "");
  if (digits.length < 11 || digits.length > 15) return null;
  if (!ALLOWED_PREFIXES.some((p) => digits.startsWith(p))) return null;
  return `+${digits}`;
}

/**
 * The number this code must go to. Auth names it in `sms.phone`. That matters when someone
 * adds or changes a phone: `user.phone` is then still empty, or the old number.
 */
export function targetPhone(event: HookEvent): string | undefined {
  return event.sms?.phone || event.user?.phone || event.user?.new_phone;
}

/** The SMS text, in Kinyarwanda and English (we don't know the person's language yet). */
export function smsText(otp: string): string {
  return `Kode yawe ya KAB: ${otp}\nYour KAB code: ${otp}\nNtuyisangize undi. Never share it.`;
}

function env(name: string): string {
  return (Deno.env.get(name) ?? "").trim();
}

/** Africa's Talking (https://africastalking.com). Throws with the reason if not sent. */
function africasTalking(): Provider {
  const username = env("AT_USERNAME");
  const apiKey = env("AT_API_KEY");
  const isTestOnly = username === "sandbox";
  return {
    name: "africastalking",
    ready: Boolean(username && apiKey),
    isTestOnly,
    async send(to, text, timeoutMs) {
      const host = isTestOnly ? "api.sandbox.africastalking.com" : "api.africastalking.com";
      // AT_API_URL is only for tests (a fake Africa's Talking); it is never set online.
      const url = env("AT_API_URL") || `https://${host}/version1/messaging`;
      const body = new URLSearchParams({ username, to, message: text });
      // A registered sender name (like "KAB"), once MTN and Airtel approve one.
      // Without it, Africa's Talking uses its shared sender name.
      const sender = env("AT_SENDER_ID");
      if (sender) body.set("from", sender);

      const res = await fetch(url, {
        method: "POST",
        headers: {
          apiKey,
          Accept: "application/json",
          "Content-Type": "application/x-www-form-urlencoded",
        },
        body,
        signal: AbortSignal.timeout(timeoutMs),
      });
      const reply = await res.text();
      if (!res.ok) throw new Error(`HTTP ${res.status} ${reply.slice(0, 200)}`);
      const recipients: AtRecipient[] = JSON.parse(reply)?.SMSMessageData?.Recipients ?? [];
      const r = recipients[0];
      // e.g. 403 InvalidPhoneNumber, 405 InsufficientBalance, 406 UserInBlacklist.
      if (!r || !AT_OK.has(Number(r.statusCode))) {
        throw new Error(`not accepted: ${r?.statusCode} ${r?.status}`);
      }
    },
  };
}

/** Pindo (https://pindo.io), Kigali. Throws with the reason if not sent. */
function pindo(): Provider {
  const token = env("PINDO_TOKEN");
  const sender = env("PINDO_SENDER");
  return {
    name: "pindo",
    // Pindo needs a sender ID on every message, so both must be saved.
    ready: Boolean(token && sender),
    isTestOnly: false,
    async send(to, text, timeoutMs) {
      // PINDO_API_URL is only for tests (a fake Pindo); it is never set online.
      const url = env("PINDO_API_URL") || "https://api.pindo.io/v1/sms/";
      const res = await fetch(url, {
        method: "POST",
        headers: {
          Authorization: `Bearer ${token}`,
          Accept: "application/json",
          "Content-Type": "application/json",
        },
        body: JSON.stringify({ to, text, sender }),
        signal: AbortSignal.timeout(timeoutMs),
      });
      const reply = await res.text();
      // 201 Created when Pindo accepts it; 401 bad token, 409 unsupported number or telco.
      if (!res.ok) throw new Error(`HTTP ${res.status} ${reply.slice(0, 200)}`);
    },
  };
}

/** The providers to try, in order: only those with keys, and no sandbox next to a real one. */
export function providersInOrder(): Provider[] {
  const all: Record<string, Provider> = { africastalking: africasTalking(), pindo: pindo() };
  const order = (env("SMS_PROVIDERS") || "africastalking,pindo")
    .split(",").map((s) => s.trim().toLowerCase()).filter(Boolean);
  const ready = order.map((n) => all[n]).filter((p): p is Provider => Boolean(p?.ready));
  const real = ready.filter((p) => !p.isTestOnly);
  return real.length > 0 ? real : ready;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return fail(405, "post_only");

  const started = Date.now();
  const secret = env("SEND_SMS_HOOK_SECRET").replace("v1,whsec_", "");
  const providers = providersInOrder();
  if (!secret || providers.length === 0) return fail(500, "sms_not_configured");

  // 1. Check that Supabase Auth really sent this (signature + timestamp).
  const raw = await req.text();
  let event: HookEvent;
  try {
    event = new Webhook(secret).verify(raw, Object.fromEntries(req.headers)) as HookEvent;
  } catch {
    return fail(401, "invalid_signature");
  }

  const otp = event.sms?.otp ?? "";
  if (!/^[0-9]{4,10}$/.test(otp)) return fail(400, "bad_code");
  const to = toE164(targetPhone(event));
  if (!to) return fail(400, "Only Rwandan phone numbers (+250) can receive KAB codes for now.");

  // 2. Try each provider in turn until one accepts the SMS.
  const text = smsText(otp);
  for (const p of providers) {
    const left = TOTAL_BUDGET_MS - (Date.now() - started);
    if (left < 500) break; // not enough time left for another try
    try {
      await p.send(to, text, Math.min(PER_PROVIDER_MS, left));
      console.log(`SMS sent by ${p.name}`);
      return json({});
    } catch (e) {
      // The log keeps the provider's reason; the app only gets a short error.
      console.error(`SMS not sent by ${p.name}:`, String(e).slice(0, 300));
    }
  }
  return fail(502, "sms_failed");
});
