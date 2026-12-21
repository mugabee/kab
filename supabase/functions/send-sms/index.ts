// send-sms: sends KAB's sign-in codes by SMS through Africa's Talking.
//
// Supabase Auth calls this function (its "Send SMS hook") instead of sending the SMS
// itself, whenever someone signs in with a phone or adds a phone to their account.
// It receives { user: { phone }, sms: { otp } } and asks Africa's Talking to send the code.
//
// Safety:
// - Only Supabase Auth can call it: every request carries a signature made with the
//   secret SEND_SMS_HOOK_SECRET, and anything without a valid signature is refused.
//   (That is why JWT checking is off: hooks run before anyone is signed in.)
// - Only Rwandan numbers (+250) get an SMS, so nobody can make KAB pay for texts abroad.
// - Keys live only in Supabase secrets (AT_USERNAME, AT_API_KEY), never in the app or Git.
//
// Online, deploy it with: supabase functions deploy send-sms --no-verify-jwt
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { Webhook } from "https://esm.sh/standardwebhooks@1.0.0";

// Numbers we send to. Rwanda only for now (MTN and Airtel).
const ALLOWED_PREFIXES = ["250"];

// Africa's Talking answers each number with a status code; these mean it was accepted.
// 100 Processed, 101 Sent, 102 Queued.
const AT_OK = new Set([100, 101, 102]);

type HookEvent = { user?: { phone?: string }; sms?: { otp?: string } };
type AtRecipient = { statusCode?: number; status?: string; number?: string };

// Every answer must be JSON, or Supabase Auth reports an internal error.
function json(body: unknown, status = 200, extra: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...extra },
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

/** The SMS text, in Kinyarwanda and English (we don't know the person's language yet). */
export function smsText(otp: string): string {
  return `Kode yawe ya KAB: ${otp}\nYour KAB code: ${otp}\nNtuyisangize undi. Never share it.`;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return fail(405, "post_only");

  const secret = (Deno.env.get("SEND_SMS_HOOK_SECRET") ?? "").replace("v1,whsec_", "");
  const username = Deno.env.get("AT_USERNAME") ?? "";
  const apiKey = Deno.env.get("AT_API_KEY") ?? "";
  if (!secret || !username || !apiKey) return fail(500, "sms_not_configured");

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
  const to = toE164(event.user?.phone);
  if (!to) return fail(400, "Only Rwandan phone numbers (+250) can receive KAB codes for now.");

  // 2. Ask Africa's Talking to send it. "sandbox" uses their free test area.
  const host = username === "sandbox" ? "api.sandbox.africastalking.com" : "api.africastalking.com";
  // AT_API_URL is only for tests (a fake Africa's Talking); it is never set online.
  const url = Deno.env.get("AT_API_URL") ?? `https://${host}/version1/messaging`;
  const body = new URLSearchParams({ username, to, message: smsText(otp) });
  // A registered sender name (like "KAB"), once MTN and Airtel approve one.
  // Without it, Africa's Talking uses its shared sender name.
  const sender = Deno.env.get("AT_SENDER_ID");
  if (sender) body.set("from", sender);

  let recipients: AtRecipient[] = [];
  try {
    const res = await fetch(url, {
      method: "POST",
      headers: {
        apiKey,
        Accept: "application/json",
        "Content-Type": "application/x-www-form-urlencoded",
      },
      body,
      // Supabase gives the whole hook about 5 seconds.
      signal: AbortSignal.timeout(4000),
    });
    const text = await res.text();
    if (!res.ok) {
      // The log shows Africa's Talking's reason; the app gets a short error.
      console.error("Africa's Talking error", res.status, text.slice(0, 300));
      return fail(502, "sms_failed");
    }
    recipients = JSON.parse(text)?.SMSMessageData?.Recipients ?? [];
  } catch (e) {
    console.error("Africa's Talking unreachable", String(e));
    return fail(502, "sms_failed");
  }

  // 3. It worked only if Africa's Talking accepted our one number.
  const r = recipients[0];
  if (!r || !AT_OK.has(Number(r.statusCode))) {
    // e.g. 403 InvalidPhoneNumber, 405 InsufficientBalance, 406 UserInBlacklist.
    console.error("SMS not accepted", r?.statusCode, r?.status);
    return fail(502, "sms_failed");
  }
  return json({});
});
