"""Tests for the send-sms Edge Function (no real SMS, no cost).

It plays both sides around the function:
- Supabase Auth: sends signed hook requests, like the real Send SMS hook does;
- Africa's Talking: a small fake server that records what the function sent.

How to run (local Supabase must be running: `supabase start`):
  1. python3 supabase/functions/send-sms/test_send_sms.py --write-env
     (writes test.env with the made-up values below; Git ignores it)
  2. supabase functions serve send-sms --no-verify-jwt --env-file supabase/functions/send-sms/test.env
  3. python3 supabase/functions/send-sms/test_send_sms.py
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
FAKE_AT_PORT = 8799
# Must match test.env. Made-up secret, used only by these tests.
HOOK_SECRET = base64.b64encode(b"kab-local-test-secret-not-real!!").decode()
TEST_ENV = f"""AT_USERNAME=kab-test
AT_API_KEY=fake-test-key
SEND_SMS_HOOK_SECRET=v1,whsec_{HOOK_SECRET}
AT_API_URL=http://host.docker.internal:{FAKE_AT_PORT}/version1/messaging
"""

received = []  # what the fake Africa's Talking got


class FakeAfricasTalking(http.server.BaseHTTPRequestHandler):
    """Answers like Africa's Talking. The number decides the answer:
    ...0405 -> not enough credit, ...0500 -> server error, anything else -> sent."""

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        form = dict(urllib.parse.parse_qsl(self.rfile.read(length).decode()))
        received.append({"form": form, "apiKey": self.headers.get("apiKey")})
        to = form.get("to", "")
        if to.endswith("0500"):
            self._send(500, {"error": "boom"})
        elif to.endswith("0405"):
            self._send(201, {"SMSMessageData": {"Message": "Sent to 0/1", "Recipients": [
                {"statusCode": 405, "status": "InsufficientBalance", "number": to}]}})
        else:
            self._send(201, {"SMSMessageData": {"Message": "Sent to 1/1", "Recipients": [
                {"statusCode": 101, "status": "Success", "number": to, "cost": "RWF 10"}]}})

    def _send(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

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


def call(phone, otp="123456", headers=None):
    body = json.dumps({"user": {"id": str(uuid.uuid4()), "phone": phone}, "sms": {"otp": otp}})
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


def main():
    server = http.server.ThreadingHTTPServer(("0.0.0.0", FAKE_AT_PORT), FakeAfricasTalking)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    # 1. A Rwandan number gets the code, sent the way Africa's Talking expects.
    received.clear()
    status, body, ctype = call("250788123456", otp="482913")
    check("Rwandan number: answers 200 with {}", status == 200 and body == {})
    check("answers are JSON", (ctype or "").startswith("application/json"))
    sent = received[0] if received else {"form": {}, "apiKey": None}
    check("one SMS request made", len(received) == 1)
    check("number sent with + (E.164)", sent["form"].get("to") == "+250788123456")
    check("message has the code", "482913" in sent["form"].get("message", ""))
    check("message in Kinyarwanda and English",
          "Kode yawe ya KAB" in sent["form"].get("message", "") and
          "Your KAB code" in sent["form"].get("message", ""))
    check("username and API key sent", sent["form"].get("username") == "kab-test"
          and sent["apiKey"] == "fake-test-key")
    check("no sender name when none is set", "from" not in sent["form"])

    # 2. Requests not signed by Supabase Auth are refused, and cost nothing.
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

    # 3. Only Rwandan numbers: nobody can make KAB pay for texts abroad.
    received.clear()
    status, body, _ = call("254712345678")
    check("Kenyan number: refused (400)", status == 400 and "error" in body)
    status, _, _ = call("15551234567")
    check("US number: refused (400)", status == 400)
    check("foreign numbers send no SMS", len(received) == 0)

    # 4. When Africa's Talking can't send, sign-in shows an error instead of waiting forever.
    status, body, _ = call("250788120405")
    check("no credit at Africa's Talking: error (502)", status == 502 and "error" in body)
    status, body, _ = call("250788120500")
    check("Africa's Talking server error: error (502)", status == 502 and "error" in body)

    # 5. A bad code from Auth is refused.
    status, _, _ = call("250788123456", otp="abc")
    check("code that isn't digits: refused (400)", status == 400)

    server.shutdown()
    failed = results.count(False)
    print(f"\n{len(results) - failed} passed, {failed} failed")
    raise SystemExit(1 if failed else 0)


if __name__ == "__main__":
    import os
    import sys
    if "--write-env" in sys.argv:
        path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "test.env")
        with open(path, "w") as f:
            f.write(TEST_ENV)
        print("wrote", path)
    else:
        main()
