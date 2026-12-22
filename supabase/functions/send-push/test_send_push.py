"""Tests for the send-push Edge Function (no real notification, no Firebase account).

It plays the sides around the function:
- KAB's database: test people, phones and notifications are made in the local database;
- Google sign-in and Firebase: a small fake server that records what the function sent.

How to run (local Supabase must be running: `supabase start`; uses docker and openssl):
  1. python3 supabase/functions/send-push/test_send_push.py --write-env
     (writes test.env with made-up values and a throwaway key; Git ignores it)
  2. supabase functions serve send-push --no-verify-jwt --env-file supabase/functions/send-push/test.env
  3. python3 supabase/functions/send-push/test_send_push.py
"""

import base64
import http.server
import json
import os
import subprocess
import threading
import urllib.error
import urllib.parse
import urllib.request

FUNCTION_URL = "http://127.0.0.1:54321/functions/v1/send-push"
FAKE_PORT = 8798
PUSH_SECRET = "test-push-secret-not-real"
DB_CONTAINER = "supabase_db_kab"
HERE = os.path.dirname(os.path.abspath(__file__))

# Test people: driver Tom, rider Ann (English, two phones, one of them dead),
# rider Bob (Kinyarwanda, one phone), Cid (no phone), Dee (deleted account).
TOM, ANN, BOB, CID, DEE = (f"00000000-0000-0000-0000-0000000008e{i}" for i in range(5))
RIDE = "00000000-0000-0000-0000-0000000008ea"
N = {k: f"00000000-0000-0000-0000-0000000008{i:02d}" for i, k in enumerate(
    ["ann_share", "bob_cancel", "cid", "dee", "ann_dead"], start=10)}

received = {"token": [], "fcm": []}


class FakeGoogle(http.server.BaseHTTPRequestHandler):
    """/token answers like Google sign-in; /fcm like Firebase Cloud Messaging.
    A phone token starting with "dead-" is unknown to Firebase (404 UNREGISTERED)."""

    def do_POST(self):
        raw = self.rfile.read(int(self.headers.get("Content-Length", 0))).decode()
        if self.path == "/token":
            received["token"].append(dict(urllib.parse.parse_qsl(raw)))
            return self._send(200, {"access_token": "fake-google-access-token", "expires_in": 3600})
        if self.path == "/fcm":
            msg = json.loads(raw)["message"]
            received["fcm"].append({"message": msg, "auth": self.headers.get("Authorization")})
            if msg["token"].startswith("dead-"):
                return self._send(404, {"error": {"status": "NOT_FOUND", "details": [
                    {"errorCode": "UNREGISTERED"}]}})
            return self._send(200, {"name": "projects/kab-test/messages/1"})
        self._send(404, {})

    def _send(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


def sql(text):
    """Runs SQL in the local database as postgres; returns the output rows."""
    out = subprocess.run(["docker", "exec", "-i", DB_CONTAINER, "psql", "-U", "postgres", "-qAt",
                          "-v", "ON_ERROR_STOP=1"], input=text, capture_output=True, text=True)
    if out.returncode != 0:
        raise SystemExit("SQL failed: " + out.stderr[-500:])
    return out.stdout.strip()


def cleanup():
    ids = ",".join(f"'{u}'" for u in (TOM, ANN, BOB, CID, DEE))
    sql(f"""
      delete from public.rides where driver_id in ({ids});
      delete from public.vehicles where driver_id in ({ids});
      delete from public.drivers where user_id in ({ids});
      delete from auth.users where id in ({ids});
    """)


def setup():
    cleanup()
    sql(f"""
      insert into auth.users (id, phone) values
        ('{TOM}', '+250780000890'), ('{ANN}', '+250780000891'), ('{BOB}', '+250780000892'),
        ('{CID}', '+250780000893'), ('{DEE}', '+250780000894');
      update public.profiles set first_name = 'Tom' where id = '{TOM}';
      update public.profiles set first_name = 'Ann', language = 'en' where id = '{ANN}';
      update public.profiles set first_name = 'Bob', language = 'rw' where id = '{BOB}';
      update public.profiles set first_name = 'Cid' where id = '{CID}';
      update public.profiles set first_name = 'Dee' where id = '{DEE}';
      insert into public.drivers (user_id, licence_number, status) values ('{TOM}', 'RW-8E0', 'approved');
      insert into public.vehicles (driver_id, plate, make_model, colour, passenger_seats)
        values ('{TOM}', 'RAE 890 E', 'Toyota Noah', 'Silver', 4);
      update public.drivers set status = 'approved' where user_id = '{TOM}';
      insert into public.rides (id, driver_id, vehicle_id, pickup, pickup_label, dropoff, dropoff_label,
                                departure_at, seats_offered, trip_fare_rwf)
        select '{RIDE}', '{TOM}', (select id from public.vehicles where driver_id = '{TOM}'),
               st_setsrid(st_makepoint(30.1035, -1.9706), 4326)::geography, 'Kicukiro',
               st_setsrid(st_makepoint(30.1127, -1.9440), 4326)::geography, 'Remera',
               now() + interval '3 hours', 4, 0;
      insert into public.device_tokens (token, user_id, platform) values
        ('ann-phone-token-android-0001', '{ANN}', 'android'),
        ('ann-phone-token-ios-000000002', '{ANN}', 'ios'),
        ('bob-phone-token-android-0001', '{BOB}', 'android'),
        ('dee-phone-token-android-0001', '{DEE}', 'android');
      insert into public.notifications (id, user_id, kind, ride_id, actor_name, amount_rwf) values
        ('{N["ann_share"]}', '{ANN}', 'share_dropped', '{RIDE}', null, 1500),
        ('{N["bob_cancel"]}', '{BOB}', 'ride_cancelled', '{RIDE}', null, null),
        ('{N["cid"]}', '{CID}', 'trip_started', '{RIDE}', null, null),
        ('{N["dee"]}', '{DEE}', 'trip_started', '{RIDE}', null, null);
      update public.profiles set deleted_at = now() where id = '{DEE}';
      -- deleting removed Dee's phone; put one back to check the function skips her anyway
      insert into public.device_tokens (token, user_id, platform)
        values ('dee-phone-token-android-0002', '{DEE}', 'android');
    """)


def call(body, secret=PUSH_SECRET):
    headers = {"Content-Type": "application/json"}
    if secret is not None:
        headers["x-push-secret"] = secret
    req = urllib.request.Request(FUNCTION_URL, data=json.dumps(body).encode(), headers=headers,
                                 method="POST")
    try:
        with urllib.request.urlopen(req, timeout=30) as res:
            return res.status, json.loads(res.read() or b"{}")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"{}")


results = []


def check(name, ok):
    results.append(ok)
    print(("ok    " if ok else "FAIL  ") + name)


def main():
    server = http.server.ThreadingHTTPServer(("0.0.0.0", FAKE_PORT), FakeGoogle)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    setup()
    try:
        # 1. Only KAB's database (with the shared secret) can make it send.
        status, _ = call({"notification_id": N["ann_share"]}, secret="wrong-secret")
        check("wrong secret: refused (403)", status == 403)
        status, _ = call({"notification_id": N["ann_share"]}, secret=None)
        check("no secret: refused (403)", status == 403)
        status, _ = call({"notification_id": "not-an-id"})
        check("bad notification id: refused (400)", status == 400)
        check("refused calls send nothing", received["fcm"] == [])

        # 2. Ann (English, two phones): her share dropped.
        status, body = call({"notification_id": N["ann_share"]})
        check("Ann: sent to both her phones", status == 200 and body.get("sent") == 2)
        msgs = [r["message"] for r in received["fcm"]]
        check("... one message per phone", sorted(m["token"] for m in msgs) ==
              ["ann-phone-token-android-0001", "ann-phone-token-ios-000000002"])
        m = msgs[0] if msgs else {"notification": {}, "data": {}}
        check("... title KAB", m["notification"].get("title") == "KAB")
        check("... the bell's sentence in English",
              m["notification"].get("body") == "Your travel cost dropped to 1,500 RWF")
        check("... data to open the right screen", m["data"] == {
            "notification_id": N["ann_share"], "kind": "share_dropped", "ride_id": RIDE})
        check("... signed in to Firebase with the Google token",
              all(r["auth"] == "Bearer fake-google-access-token" for r in received["fcm"]))
        t = received["token"][0] if received["token"] else {}
        check("Google sign-in uses the service account (JWT bearer)",
              t.get("grant_type") == "urn:ietf:params:oauth:grant-type:jwt-bearer"
              and len(t.get("assertion", "").split(".")) == 3)
        claims = json.loads(base64.urlsafe_b64decode(t["assertion"].split(".")[1] + "==")) if t else {}
        check("... asking only for Firebase messaging",
              claims.get("scope") == "https://www.googleapis.com/auth/firebase.messaging")

        # 3. Bob (Kinyarwanda): the driver cancelled.
        received["fcm"].clear()
        status, body = call({"notification_id": N["bob_cancel"]})
        check("Bob: sent to his phone", status == 200 and body.get("sent") == 1)
        bob = received["fcm"][0]["message"] if received["fcm"] else {"notification": {}}
        check("... the bell's sentence in Kinyarwanda",
              bob["notification"].get("body") == "Umushoferi yahagaritse uru rugendo")
        check("... Google sign-in reused (not asked again)", len(received["token"]) == 1)

        # 4. No phone, or a deleted account: nothing sent.
        received["fcm"].clear()
        status, body = call({"notification_id": N["cid"]})
        check("Cid has no phone: nothing sent", status == 200 and body.get("sent") == 0)
        status, body = call({"notification_id": N["dee"]})
        check("Dee deleted her account: nothing sent", status == 200 and body.get("sent") == 0)
        check("... no message reached Firebase", received["fcm"] == [])

        # 5. The other alerts: the right sentence, with and without a ride.
        def said(kind, person, ride=None, name=None, amount=None):
            q = lambda v: "null" if v is None else f"'{v}'"
            n_id = sql(f"""insert into public.notifications (user_id, kind, ride_id, actor_name, amount_rwf)
                           values ('{person}', '{kind}', {q(ride)}, {q(name)}, {amount if amount is not None else 'null'})
                           returning id""")
            received["fcm"].clear()
            call({"notification_id": n_id})
            return received["fcm"][0]["message"] if received["fcm"] else {"notification": {}, "data": {}}

        for kind, args, en, rw in [
            ("driver_approved", {}, "You are approved as a driver. You can now post rides.",
             "Wemejwe nk'umushoferi. Ubu ushobora gutanga ingendo."),
            ("driver_rejected", {}, "Your driver application needs changes. See the reason in KAB.",
             "Ubusabe bwawe bwo kuba umushoferi bukeneye gukosorwa. Reba impamvu muri KAB."),
            ("new_application", {"name": "Tom"}, "Tom applied to be a driver", "Tom arasaba kuba umushoferi"),
            ("new_report", {}, "There is a new report to review", "Hari raporo nshya yo gusuzuma"),
            ("chat_message", {"ride": RIDE, "name": "Tom"}, "Tom wrote in your ride's chat",
             "Tom yanditse mu kiganiro cy'urugendo"),
            ("ride_not_started", {"ride": RIDE}, "Your ride was cancelled because the driver didn't start it",
             "Urugendo rwawe rwahagaritswe kuko umushoferi atarutangiye"),
            ("my_ride_not_started", {"ride": RIDE},
             "Your ride was cancelled because it wasn't started. Your riders were told.",
             "Urugendo rwawe rwahagaritswe kuko rutatangiye. Abagenzi bawe babimenyeshejwe."),
            ("trip_not_ended", {"ride": RIDE}, "Is your trip over? Open it and tap End trip.",
             "Urugendo rwawe rwarangiye? Rufungure ukande Soza urugendo."),
            ("trip_auto_ended", {"ride": RIDE}, "KAB ended your trip because it was still open",
             "KAB yasoje urugendo rwawe kuko rwari rugifunguye"),
            ("trip_ended", {"ride": RIDE, "amount": 0}, "You have arrived. Nothing to pay during the beta.",
             "Wageze. Nta kwishyura mu gihe cy'igerageza."),
        ]:
            check(f"{kind}: English", said(kind, ANN, **args)["notification"].get("body") == en)
            check(f"{kind}: Kinyarwanda", said(kind, BOB, **args)["notification"].get("body") == rw)
        check("no ride: the phone still gets text data", said("driver_approved", BOB)["data"].get("ride_id") == "")
        at = sql(f"select to_char(departure_at at time zone 'Africa/Kigali', 'HH24:MI') from public.rides where id = '{RIDE}'")
        check("reminder: the departure time in Kigali",
              said("rider_reminder", ANN, ride=RIDE)["notification"].get("body") == f"Your ride leaves at {at}")
        check("reminder: Kinyarwanda",
              said("driver_reminder", BOB, ride=RIDE)["notification"].get("body") == f"Urugendo rwawe ruhaguruka saa {at}")

        # 6. A phone Firebase no longer knows (KAB uninstalled) is forgotten.
        sql(f"""insert into public.device_tokens (token, user_id, platform)
                  values ('dead-phone-token-android-01', '{ANN}', 'android');
                insert into public.notifications (id, user_id, kind, ride_id)
                  values ('{N["ann_dead"]}', '{ANN}', 'trip_started', '{RIDE}');""")
        received["fcm"].clear()
        status, body = call({"notification_id": N["ann_dead"]})
        check("dead phone: the other two still get it",
              status == 200 and body.get("sent") == 2 and body.get("removed") == 1)
        left = sql("select count(*) from public.device_tokens where token like 'dead-%'")
        check("... and the dead phone is removed", left == "0")
    finally:
        cleanup()
        server.shutdown()

    failed = results.count(False)
    print(f"\n{len(results) - failed} passed, {failed} failed")
    raise SystemExit(1 if failed else 0)


def write_env():
    """A throwaway RSA key stands in for the Firebase service account's key."""
    key = subprocess.run(["openssl", "genpkey", "-algorithm", "RSA", "-pkeyopt",
                          "rsa_keygen_bits:2048"], capture_output=True, text=True, check=True).stdout
    sa = {"type": "service_account", "project_id": "kab-test",
          "client_email": "push@kab-test.iam.gserviceaccount.com", "private_key": key}
    path = os.path.join(HERE, "test.env")
    with open(path, "w") as f:
        f.write(f"PUSH_SECRET={PUSH_SECRET}\n")
        f.write(f"FCM_SERVICE_ACCOUNT={json.dumps(sa)}\n")
        f.write(f"GOOGLE_TOKEN_URL=http://host.docker.internal:{FAKE_PORT}/token\n")
        f.write(f"FCM_API_URL=http://host.docker.internal:{FAKE_PORT}/fcm\n")
    print("wrote", path)


if __name__ == "__main__":
    import sys
    if "--write-env" in sys.argv:
        write_env()
    else:
        main()
