"""Tests for the send-sms Edge Function (no real SMS, no cost).

It plays all sides around the function:
- Supabase Auth: sends signed hook requests, like the real Send SMS hook does;
- Africa's Talking and Pindo: a small fake server that records what the function sent.

The function reads its settings when it starts, so each setup ("config") runs separately:
- both:              Africa's Talking first, Pindo second (the normal online setup)
- sandbox_and_pindo: Africa's Talking sandbox + Pindo: the sandbox must be skipped
- at_only:           only Africa's Talking: a failure gives an error, no other try

How to run (local Supabase must be running: `supabase start`):
  1. python3 supabase/functions/send-sms/test_send_sms.py --write-env
     (writes test.<config>.env files with made-up values; Git ignores them)
  2. For each config (both, sandbox_and_pindo, at_only):
       supabase functions serve send-sms --no-verify-jwt --env-file supabase/functions/send-sms/test.<config>.env
       python3 supabase/functions/send-sms/test_send_sms.py <config>
"""

import base64
import hashlib
import hmac
import http.server
import json
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid

FUNCTION_URL = "http://127.0.0.1:54321/functions/v1/send-sms"
FAKE_PORT = 8799
# Made-up secret, used only by these tests.
HOOK_SECRET = base64.b64encode(b"kab-local-test-secret-not-real!!").decode()

COMMON = f"""SEND_SMS_HOOK_SECRET=v1,whsec_{HOOK_SECRET}
AT_API_URL=http://host.docker.internal:{FAKE_PORT}/version1/messaging
PINDO_API_URL=http://host.docker.internal:{FAKE_PORT}/v1/sms/
"""
CONFIGS = {
    "both": COMMON + "AT_USERNAME=kab-test\nAT_API_KEY=fake-at-key\n"
                     "PINDO_TOKEN=fake-pindo-token\nPINDO_SENDER=KABTEST\n",
    "sandbox_and_pindo": COMMON + "AT_USERNAME=sandbox\nAT_API_KEY=fake-at-key\n"
                                  "PINDO_TOKEN=fake-pindo-token\nPINDO_SENDER=KABTEST\n",
    "at_only": COMMON + "AT_USERNAME=kab-test\nAT_API_KEY=fake-at-key\n",
}

received = []  # what the fake providers got: {"provider", "form" or "json", headers}


class FakeProviders(http.server.BaseHTTPRequestHandler):
    """Answers like Africa's Talking (/version1/messaging) and Pindo (/v1/sms/).
    The number decides the answer:
      ...0405  Africa's Talking: not enough credit
      ...0500  Africa's Talking: server error
      ...0401  Africa's Talking: bad key (like an account that isn't active)
      ...0408  Africa's Talking: too slow (answers after 3.5 s)
      ...0599  both providers: server error
      anything else: sent."""

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        raw = self.rfile.read(length).decode()
        if self.path.startswith("/version1/messaging"):
            form = dict(urllib.parse.parse_qsl(raw))
            received.append({"provider": "africastalking", "form": form,
                             "apiKey": self.headers.get("apiKey")})
            to = form.get("to", "")
            if to.endswith("0408"):
                time.sleep(3.5)
            if to.endswith(("0500", "0599")):
                return self._send(500, {"error": "boom"})
            if to.endswith("0401"):
                return self._send(401, {"errorMessage": "The supplied authentication is invalid"})
            if to.endswith("0405"):
                return self._send(201, {"SMSMessageData": {"Message": "Sent to 0/1", "Recipients": [
                    {"statusCode": 405, "status": "InsufficientBalance", "number": to}]}})
            return self._send(201, {"SMSMessageData": {"Message": "Sent to 1/1", "Recipients": [
                {"statusCode": 101, "status": "Success", "number": to, "cost": "RWF 10"}]}})
        if self.path.startswith("/v1/sms"):
            body = json.loads(raw or "{}")
            received.append({"provider": "pindo", "json": body,
                             "auth": self.headers.get("Authorization"),
                             "ctype": self.headers.get("Content-Type")})
            if body.get("to", "").endswith("0599"):
                return self._send(500, {"message": "boom"})
            return self._send(201, {"sms_id": 1, "status": "sent", "to": body.get("to")})
        self._send(404, {})

    def _send(self, status, body):
        data = json.dumps(body).encode()
        try:
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            pass  # the function stopped waiting (timeout test)

    def log_message(self, *args):
        pass


def signed_headers(body, secret=HOOK_SECRET, timestamp=None):
    """Standard Webhooks signature, as Supabase Auth makes it."""
    msg_id = f"msg_{uuid.uuid4().hex}"
    ts = str(int(timestamp if timestamp is not None else time.time()))
    key = base64.b64decode(secret)
    sig = base64.b64encode(hmac.new(key, f"{msg_id}.{ts}.{body}".encode(), hashlib.sha256).digest())
    return {"webhook-id": msg_id, "webhook-timestamp": ts,
            "webhook-signature": f"v1,{sig.decode()}", "Content-Type": "application/json"}


def call(phone, otp="123456", headers=None, user=None, sms_phone=None):
    """[user] replaces the user's phone fields; [sms_phone] is where Auth says to send."""
    sms = {"otp": otp} | ({"phone": sms_phone} if sms_phone else {})
    body = json.dumps({"user": {"id": str(uuid.uuid4()), **(user or {"phone": phone})}, "sms": sms})
    req = urllib.request.Request(FUNCTION_URL, data=body.encode(),
                                 headers=headers or signed_headers(body), method="POST")
    try:
        with urllib.request.urlopen(req, timeout=20) as res:
            return res.status, json.loads(res.read() or b"{}"), res.headers.get("Content-Type")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"{}"), e.headers.get("Content-Type")


results = []


def check(name, ok):
    results.append(ok)
    print(("ok    " if ok else "FAIL  ") + name)


def providers_used():
    return [r["provider"] for r in received]


def test_both():
    # 1. Normal case: Africa's Talking sends it, Pindo isn't asked.
    received.clear()
    status, body, ctype = call("250788123456", otp="482913")
    check("Rwandan number: answers 200 with {}", status == 200 and body == {})
    check("answers are JSON", (ctype or "").startswith("application/json"))
    check("only Africa's Talking asked when it works", providers_used() == ["africastalking"])
    sent = received[0] if received else {"form": {}, "apiKey": None}
    check("number sent with + (E.164)", sent["form"].get("to") == "+250788123456")
    check("message has the code", "482913" in sent["form"].get("message", ""))
    check("message in Kinyarwanda and English",
          "Kode yawe ya KAB" in sent["form"].get("message", "") and
          "Your KAB code" in sent["form"].get("message", ""))
    check("Africa's Talking: username and API key sent",
          sent["form"].get("username") == "kab-test" and sent["apiKey"] == "fake-at-key")
    check("Africa's Talking: no sender name when none is set", "from" not in sent["form"])

    # 2. Africa's Talking fails in different ways: Pindo sends the code instead.
    for phone, why in [("250788120405", "no credit"), ("250788120500", "server error"),
                       ("250788120401", "bad key / account not active")]:
        received.clear()
        status, body, _ = call(phone, otp="555111")
        check(f"Africa's Talking {why}: Pindo sends it (200)",
              status == 200 and providers_used() == ["africastalking", "pindo"])
    p = received[-1] if received else {"json": {}, "auth": None, "ctype": None}
    check("Pindo: bearer token sent", p.get("auth") == "Bearer fake-pindo-token")
    check("Pindo: JSON with to, text and sender",
          (p.get("ctype") or "").startswith("application/json")
          and p["json"].get("to") == "+250788120401"
          and "555111" in p["json"].get("text", "")
          and p["json"].get("sender") == "KABTEST")

    # 3. Africa's Talking too slow: Pindo still answers within Supabase's 5 seconds.
    received.clear()
    t0 = time.time()
    status, _, _ = call("250788120408")
    took = time.time() - t0
    check("Africa's Talking slow: Pindo sends it (200)",
          status == 200 and providers_used() == ["africastalking", "pindo"])
    check(f"... and the answer comes within 5 s ({took:.1f} s)", took < 5)

    # 4. Both fail: a short error, so the app shows a message instead of waiting.
    received.clear()
    status, body, _ = call("250788120599")
    check("both providers fail: error (502)", status == 502 and "error" in body)
    check("... after trying both", providers_used() == ["africastalking", "pindo"])

    # 5. Requests not signed by Supabase Auth are refused, and cost nothing.
    received.clear()
    body = json.dumps({"user": {"phone": "250788123456"}, "sms": {"otp": "111111"}})
    wrong = base64.b64encode(b"someone-else-secret-0123456789ab").decode()
    status, _, _ = call("250788123456", headers=signed_headers(body, secret=wrong))
    check("wrong signature: refused (401)", status == 401)
    status, _, _ = call("250788123456", headers={"Content-Type": "application/json"})
    check("no signature: refused (401)", status == 401)
    status, _, _ = call("250788123456", headers=signed_headers(body, timestamp=time.time() - 3600))
    check("old signed request (replay): refused (401)", status == 401)
    check("refused requests send no SMS", len(received) == 0)

    # 6. Only Rwandan numbers: nobody can make KAB pay for texts abroad.
    status, body, _ = call("254712345678")
    check("Kenyan number: refused (400)", status == 400 and "error" in body)
    status, _, _ = call("15551234567")
    check("US number: refused (400)", status == 400)
    check("foreign numbers send no SMS", len(received) == 0)

    # 7. Adding or changing a phone: the code goes to the new number, never the old one.
    received.clear()
    status, _, _ = call(None, user={"phone": "", "new_phone": "250788000222"}, sms_phone="250788000222")
    check("adding a first phone: sent to the new number",
          status == 200 and [r["form"]["to"] for r in received] == ["+250788000222"])
    received.clear()
    status, _, _ = call(None, user={"phone": "250788123456", "new_phone": "250788000222"},
                        sms_phone="250788000222")
    check("changing the phone: sent to the new number",
          status == 200 and [r["form"]["to"] for r in received] == ["+250788000222"])
    received.clear()
    status, _, _ = call(None, user={"phone": "", "new_phone": "250788000222"})
    check("adding a phone, older Auth without sms.phone: still sent",
          status == 200 and [r["form"]["to"] for r in received] == ["+250788000222"])
    received.clear()
    status, _, _ = call(None, user={"phone": "250788123456"}, sms_phone="254712345678")
    check("changing to a foreign number: refused, nothing sent", status == 400 and not received)

    # 8. A bad code from Auth is refused.
    status, _, _ = call("250788123456", otp="abc")
    check("code that isn't digits: refused (400)", status == 400)


def test_sandbox_and_pindo():
    # The sandbox only reaches Africa's Talking's simulator, so a real provider wins.
    received.clear()
    status, _, _ = call("250788123456")
    check("sandbox next to Pindo: Pindo sends it (200)", status == 200)
    check("... and the sandbox isn't asked", providers_used() == ["pindo"])


def test_at_only():
    # Only one provider: its failure is the answer, nothing else is tried.
    received.clear()
    status, _, _ = call("250788123456")
    check("Africa's Talking alone: sends it (200)", status == 200
          and providers_used() == ["africastalking"])
    received.clear()
    status, body, _ = call("250788120405")
    check("Africa's Talking alone, no credit: error (502)", status == 502 and "error" in body)
    check("... and no other provider asked", providers_used() == ["africastalking"])


def main(config):
    server = http.server.ThreadingHTTPServer(("0.0.0.0", FAKE_PORT), FakeProviders)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    print(f"config: {config}")
    {"both": test_both, "sandbox_and_pindo": test_sandbox_and_pindo,
     "at_only": test_at_only}[config]()
    server.shutdown()
    failed = results.count(False)
    print(f"\n{len(results) - failed} passed, {failed} failed")
    raise SystemExit(1 if failed else 0)


if __name__ == "__main__":
    import os
    import sys
    here = os.path.dirname(os.path.abspath(__file__))
    if "--write-env" in sys.argv:
        for name, text in CONFIGS.items():
            path = os.path.join(here, f"test.{name}.env")
            with open(path, "w") as f:
                f.write(text)
            print("wrote", path)
    else:
        main(sys.argv[1] if len(sys.argv) > 1 else "both")
