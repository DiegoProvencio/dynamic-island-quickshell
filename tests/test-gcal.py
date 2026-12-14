"""Tests of scripts/gcal.py against a fake Google on 127.0.0.1 and a fake
secret-tool and xdg-open in PATH. No network, no keyring, no browser.

After every test, the arguments and environment of each program started, all
the output and every file written are searched for secrets.
"""
import base64
import contextlib
import datetime
import hashlib
import http.server
import io
import json
import os
import re
import socket
import stat
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import urllib.error
import urllib.parse
import urllib.request
import warnings

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, "scripts", "gcal.py")

# Nothing from the desktop: no proxy, and a bus that does not exist.
for name in list(os.environ):
    if name.lower().endswith("_proxy"):
        del os.environ[name]
os.environ["DBUS_SESSION_BUS_ADDRESS"] = "unix:path=/nonexistent/bus"
os.environ["TZ"] = "Europe/Madrid"
time.tzset()

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(ROOT, "scripts"))
import gcal     # noqa: E402

REAL = {name: getattr(gcal, name) for name in ("AUTH_URL", "TOKEN_URL", "REVOKE_URL", "API_URL")}

CLIENT_ID = "1234-abc.apps.googleusercontent.com"
CLIENT_SECRET = "GOCSPX-client-secret"
REFRESH = "1//refresh-token-secret"
ACCESS = "ya29.access-token-secret"
CODE = "4/auth-code-secret"
MAIL = "someone@example.com"
OTHER_MAIL = "colleague@example.org"
BOTH = f"{gcal.EVENTS_SCOPE} {gcal.LIST_SCOPE}"

FAKE_SECRET_TOOL = r'''#!%s -I
import json, os, sys, time
home = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
action, args = sys.argv[1], [a for a in sys.argv[2:] if not a.startswith("--")]
with open(home + "/calls", "a") as log:
    log.write(json.dumps({"argv": sys.argv, "env": dict(os.environ)}) + "\n")
flag = lambda name: os.path.exists(home + "/" + name)
if flag("nobus"):
    sys.stderr.write("secret-tool: Cannot autolaunch D-Bus without X11 $DISPLAY\n")
    sys.exit(1)
try:
    vault = json.load(open(home + "/vault"))
except FileNotFoundError:
    vault = {}
key = " ".join(args)
def save():
    with open(home + "/vault", "w") as out:
        json.dump(vault, out)
if action in ("lookup", "store") and flag("locked"):
    # The dialog: answered when `password` exists, dismissed otherwise.
    if not flag("password"):
        sys.exit(1)
    os.unlink(home + "/locked")
if action == "store":
    if flag("slowstore"):
        time.sleep(1.5)
    vault[key] = sys.stdin.read()
    save()
elif action == "lookup":
    if key not in vault:
        sys.exit(1)
    sys.stdout.write(vault[key])
elif action == "clear":
    if not flag("locked") and not flag("stuck"):
        vault.pop(key, None)
        save()
elif action == "search" and key in vault:
    print("[/org/freedesktop/secrets/collection/login/1]")
    print("label = Island calendar")
    if flag("locked"):
        sys.stderr.write("secret-tool: Cannot get secret of a locked object\n")
    else:
        print("secret = " + vault[key])
    print("created = 2026-12-01 10:00:00\nmodified = 2026-12-01 10:00:00")
    sys.stderr.write("attribute.service = island-shell-calendar\nattribute.kind = " + args[-1] + "\n")
''' % sys.executable

FAKE_XDG_OPEN = r'''#!%s -I
import json, os, sys
home = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
with open(home + "/calls", "a") as log:
    log.write(json.dumps({"argv": sys.argv, "env": dict(os.environ)}) + "\n")
if os.path.exists(home + "/nobrowser"):
    sys.exit(3)
with open(home + "/opened.part", "w") as out:
    out.write(sys.argv[1])
os.rename(home + "/opened.part", home + "/opened")
''' % sys.executable


class Google(http.server.ThreadingHTTPServer):
    """Token, revocation and Calendar endpoints; `fail` scripts the bad days."""

    daemon_threads = True
    block_on_close = False

    def __init__(self):
        super().__init__(("127.0.0.1", 0), GoogleHandler)
        self.url = f"http://127.0.0.1:{self.server_address[1]}"
        self.requests = []
        self.fail = {}              # path prefix -> list of (status, body, headers)
        self.scope = BOTH
        self.challenge = None
        self.verifiers = []
        self.calendars = [[
            {"id": MAIL, "summary": MAIL, "backgroundColor": "#16a765", "selected": True,
             "primary": True, "accessRole": "owner"},
            {"id": "hidden@group.calendar.google.com", "summary": "Hidden", "accessRole": "reader"}]]
        self.events = {}            # calendar id -> pages
        self.reminders = []         # the default ones of its calendars

    def paths(self):
        return [path for _, path, _ in self.requests]


class GoogleHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def answer(self, status, body, headers=()):
        data = body if isinstance(body, bytes) else json.dumps(body).encode()
        self.send_response(status)
        for name, value in headers:
            self.send_header(name, value)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def failed(self, path):
        for prefix, answers in self.server.fail.items():
            if path.startswith(prefix) and answers:
                self.answer(*answers.pop(0))
                return True
        return False

    def do_POST(self):
        google = self.server
        form = dict(urllib.parse.parse_qsl(self.rfile.read(int(self.headers["Content-Length"])).decode()))
        google.requests.append(("POST", self.path, form))
        if self.failed(self.path):
            return
        if self.path == "/revoke":
            return self.answer(200, {})
        if form.get("client_id") != CLIENT_ID or form.get("client_secret") != CLIENT_SECRET:
            return self.answer(401, {"error": "invalid_client"})
        tokens = {"access_token": ACCESS, "expires_in": 3599, "token_type": "Bearer", "scope": google.scope}
        if form["grant_type"] == "refresh_token":
            good = form["refresh_token"] == REFRESH
        else:
            google.verifiers.append(form["code_verifier"])
            digest = hashlib.sha256(form["code_verifier"].encode()).digest()
            good = (form["code"] == CODE
                    and base64.urlsafe_b64encode(digest).rstrip(b"=").decode() == google.challenge)
            tokens["refresh_token"] = REFRESH
        self.answer(*((200, tokens) if good else (400, {"error": "invalid_grant"})))

    def do_GET(self):
        google = self.server
        url = urllib.parse.urlsplit(self.path)
        query = dict(urllib.parse.parse_qsl(url.query))
        google.requests.append(("GET", url.path, query))
        if self.failed(url.path):
            return
        if self.headers["Authorization"] != "Bearer " + ACCESS:
            return self.answer(401, {"error": {"code": 401}})
        if url.path == "/users/me/calendarList":
            pages = google.calendars
        else:
            pages = google.events.get(urllib.parse.unquote(url.path.split("/")[2]), [[]])
        number = int(query.get("pageToken", "0"))
        body = {"items": pages[number], "summary": MAIL, "defaultReminders": google.reminders}
        if number + 1 < len(pages):
            body["nextPageToken"] = str(number + 1)
        self.answer(200, body)


def timed(name, start, end, **more):
    return {"id": name, "status": "confirmed", "summary": name,
            "start": {"dateTime": start}, "end": {"dateTime": end}, **more}


def whole_day(name, start, end, **more):
    return {"id": name, "status": "confirmed", "summary": name,
            "start": {"date": start}, "end": {"date": end}, **more}


def api_error(status, reason):
    body = {"error": {"code": status, "message": "for " + MAIL, "errors": [{"reason": reason}]}}
    return status, body, ()


class GcalTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(prefix="gcal-test-")
        self.addCleanup(folder.cleanup)
        self.folder = folder.name
        self.home = os.path.join(self.folder, "home")
        self.cache_home = os.path.join(self.folder, "cache")
        self.bin = os.path.join(self.folder, "bin")
        for path in (self.home, self.bin):
            os.mkdir(path)
        self.program("secret-tool", FAKE_SECRET_TOOL)
        self.program("xdg-open", FAKE_XDG_OPEN)

        # Only the fakes: the real secret-tool must be out of reach.
        before = dict(os.environ)
        self.addCleanup(lambda: (os.environ.clear(), os.environ.update(before)))
        os.environ.update(PATH=self.bin, HOME=self.home, XDG_CACHE_HOME=self.cache_home)

        self.google = Google()
        threading.Thread(target=self.google.serve_forever, kwargs={"poll_interval": 0.02}, daemon=True).start()
        self.addCleanup(self.google.server_close)
        self.addCleanup(self.google.shutdown)
        self.replace(AUTH_URL=self.google.url + "/auth", TOKEN_URL=self.google.url + "/token",
                     REVOKE_URL=self.google.url + "/revoke", API_URL=self.google.url,
                     RETRY_WAIT=0.01, LOGIN_LIMIT=10, LOCK_WAIT=5, TIMEOUT=5)
        # On purpose: xdg-open may live as long as the browser it started.
        warnings.filterwarnings("ignore", "subprocess .* is still running", ResourceWarning)
        self.output = ""
        self.addCleanup(self.look_for_leaks)

    def replace(self, **values):
        for name, value in values.items():
            self.addCleanup(setattr, gcal, name, getattr(gcal, name))
            setattr(gcal, name, value)

    def program(self, name, text):
        path = os.path.join(self.bin, name)
        with open(path, "w") as out:
            out.write(text)
        os.chmod(path, 0o755)

    def flag(self, name, on=True):
        path = os.path.join(self.folder, name)
        if on:
            open(path, "w").close()
        else:
            os.unlink(path)

    def calls(self):
        try:
            with open(os.path.join(self.folder, "calls")) as log:
                return [json.loads(line) for line in log]
        except FileNotFoundError:
            return []

    def actions(self):
        return [call["argv"][1] for call in self.calls() if call["argv"][0].endswith("secret-tool")]

    def vault(self):
        try:
            with open(os.path.join(self.folder, "vault")) as vault:
                return {key.split()[-1]: json.loads(value) for key, value in json.load(vault).items()}
        except FileNotFoundError:
            return {}

    def look_for_leaks(self):
        places = {"output": self.output, "programs": json.dumps(self.calls())}
        for base in (self.cache_home, self.home):
            for path, _, names in os.walk(base):
                for name in names:
                    with open(os.path.join(path, name), encoding="utf-8") as found:
                        places[name] = name + found.read()
        for secret in (CLIENT_SECRET, REFRESH, ACCESS, CODE, MAIL, OTHER_MAIL, *self.google.verifiers):
            for place, text in places.items():
                self.assertNotIn(secret, text, f"leaked in {place}")

    def run_gcal(self, *args):
        """Runs a command in this process; returns (its JSON, exit status)."""
        out, err = io.StringIO(), io.StringIO()
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = gcal.main(list(args))
        self.output += out.getvalue() + err.getvalue()
        self.assertEqual(err.getvalue(), "")
        self.assertEqual(out.getvalue().count("\n"), 1)
        result = json.loads(out.getvalue())
        self.assertEqual(set(result), {"state", "reason", "message", "syncedAt", "covers", "calendars"})
        return result, code

    def expect(self, args, state, reason="", code=0):
        result, status = self.run_gcal(*args)
        self.assertEqual((result["state"], result["reason"], status), (state, reason, code), result)
        return result

    def download(self, data=None):
        path = os.path.join(self.folder, "client.json")
        with open(path, "w") as out:
            json.dump(data if data is not None else {"installed": {
                "client_id": CLIENT_ID, "client_secret": CLIENT_SECRET, "project_id": "p",
                "auth_uri": "https://evil.example/auth", "token_uri": "https://evil.example/token"}}, out)
        return path

    def sign_in(self):
        """Puts both secrets in the fake keyring, as a past login would."""
        prefix = "service island-shell-calendar kind "
        with open(os.path.join(self.folder, "vault"), "w") as vault:
            json.dump({prefix + "client": json.dumps({"client_id": CLIENT_ID, "client_secret": CLIENT_SECRET}),
                       prefix + "token": json.dumps({"client_id": CLIENT_ID, "refresh_token": REFRESH,
                                                     "scopes": BOTH.split()})}, vault)

    def cache(self):
        with open(gcal.cache_path(), encoding="utf-8") as cached:
            return json.load(cached)

    def events(self):
        return {event["id"]: event for event in self.cache()["events"]}

    def login(self, visit):
        """Runs login while `visit(redirect, state, query)` plays the browser."""
        problems = []

        def browse():
            path = os.path.join(self.folder, "opened")
            limit = time.monotonic() + 10
            while not os.path.exists(path) and time.monotonic() < limit:
                time.sleep(0.01)
            try:
                with open(path) as opened:
                    query = dict(urllib.parse.parse_qsl(urllib.parse.urlsplit(opened.read()).query))
                self.google.challenge = query["code_challenge"]
                visit(query["redirect_uri"], query["state"], query)
            except Exception as problem:
                problems.append(problem)

        browser = threading.Thread(target=browse)
        browser.start()
        result = self.run_gcal("login")
        browser.join()
        if problems:
            raise problems[0]
        return result

    def visit(self, address, **query):
        try:
            with urllib.request.urlopen(f"{address}?{urllib.parse.urlencode(query)}", timeout=5) as page:
                return page.status
        except urllib.error.HTTPError as error:
            with error:
                return error.code


class Setup(GcalTest):
    def test_before_setup(self):
        result = self.expect(["status"], "unset")
        self.assertEqual((result["syncedAt"], result["covers"], result["calendars"]), (None, None, []))
        self.expect(["sync"], "unset", code=1)
        self.expect(["login"], "unset", code=1)

    def test_setup(self):
        result = self.expect(["setup", self.download()], "signedout")
        self.assertIn("delete", result["message"])
        # The addresses in the file are not kept, let alone used.
        self.assertEqual(self.vault(), {"client": {"client_id": CLIENT_ID, "client_secret": CLIENT_SECRET}})
        self.expect(["status"], "signedout")
        self.expect(["sync"], "signedout", code=1)

    def test_bad_files(self):
        self.expect(["setup", os.path.join(self.folder, "missing")], "error", "badfile", 1)
        for data, reason in (([], "badfile"), ({}, "badfile"), ({"installed": []}, "badfile"),
                             ({"installed": {"client_id": "x y"}}, "badfile"),
                             ({"web": {"client_id": CLIENT_ID}}, "notdesktop")):
            self.expect(["setup", self.download(data)], "error", reason, 1)
        self.assertEqual(self.vault(), {})

    def test_another_client_forgets_the_old_calendar(self):
        self.sign_in()
        self.expect(["sync"], "ok")
        other = {"installed": {"client_id": "999-z.apps.googleusercontent.com"}}
        self.expect(["setup", self.download(other)], "signedout")
        self.assertFalse(os.path.exists(gcal.cache_path()))

    def test_unconfirmed_client_forgets_the_calendar(self):
        self.sign_in()
        self.expect(["sync"], "ok")
        self.expect(["setup", self.download()], "ok")           # known to be the same
        self.assertTrue(os.path.exists(gcal.cache_path()))
        self.flag("locked")
        self.flag("password")
        self.expect(["setup", self.download()], "ok")
        self.assertFalse(os.path.exists(gcal.cache_path()))

    def test_dismissed_dialog(self):
        self.flag("locked")
        self.expect(["setup", self.download()], "locked", code=1)
        self.assertEqual(self.vault(), {})

    def test_usage_does_not_repeat_what_it_was_given(self):
        for args in ([], ["nothing"], ["login", CLIENT_SECRET], ["sync", "--ask", REFRESH], ["setup"]):
            self.expect(args, "error", "usage", 1)

    def test_surprises_are_not_quoted(self):
        def explode(*_):
            raise RuntimeError(REFRESH)
        self.sign_in()
        self.replace(update=explode)
        self.expect(["sync"], "error", "internal", 1)


class Login(GcalTest):
    def setUp(self):
        super().setUp()
        self.expect(["setup", self.download()], "signedout")

    def test_login(self):
        self.google.events[MAIL] = [[timed("a", "2026-12-14T09:30:00+01:00", "2026-12-14T10:00:00+01:00")]]
        seen = {}

        def visit(redirect, state, query):
            seen.update(query)
            self.assertEqual(self.visit(redirect + "/", state=state, code=CODE), 200)
        result, code = self.login(visit)
        self.assertEqual((result["state"], code), ("ok", 0), result)
        self.assertEqual(self.vault()["token"]["refresh_token"], REFRESH)
        self.assertEqual(list(self.events()), ["a"])
        self.assertRegex(seen["redirect_uri"], r"^http://127\.0\.0\.1:\d+$")
        self.assertEqual(seen["code_challenge_method"], "S256")
        self.assertEqual(set(seen["scope"].split()), {gcal.EVENTS_SCOPE, gcal.LIST_SCOPE})
        self.assertEqual(self.google.requests[0][2]["redirect_uri"], seen["redirect_uri"])
        self.assertNotIn("lookup", self.actions())
        self.expect(["status"], "ok")

    def test_only_the_right_state_counts(self):
        def visit(redirect, state, _):
            for query in ({"state": "wrong", "code": "stolen"}, {"code": "stolen"}, {"state": state},
                          {"state": "ñ", "error": "access_denied"}):
                self.assertEqual(self.visit(redirect + "/", **query), 400)
            self.assertEqual(self.visit(redirect + "/other", state=state, code="stolen"), 400)
            # A spare connection left open must not block the answer.
            port = urllib.parse.urlsplit(redirect).port
            with socket.create_connection(("127.0.0.1", port)):
                self.assertEqual(self.visit(redirect + "/", state=state, code=CODE), 200)
        self.assertEqual(self.login(visit)[0]["state"], "ok")
        self.assertEqual([form["code"] for _, path, form in self.google.requests if path == "/token"], [CODE])

    def test_second_answer_is_refused(self):
        server = gcal.Callback("s")
        threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.02}, daemon=True).start()
        address = f"http://127.0.0.1:{server.server_address[1]}/"
        self.assertEqual(server.server_address[0], "127.0.0.1")
        self.assertEqual(self.visit(address, state="s", code="first"), 200)
        self.assertEqual(self.visit(address, state="s", code="second"), 400)
        self.assertEqual(server.answer["code"], ["first"])
        server.shutdown()
        server.server_close()

    def test_wrong_state_alone_runs_out_of_time(self):
        self.replace(LOGIN_LIMIT=1)
        result, code = self.login(lambda redirect, *_: self.visit(redirect + "/", state="wrong", code=CODE))
        self.assertEqual((result["state"], result["reason"], code), ("error", "timeout", 1))
        self.assertNotIn("token", self.vault())
        self.assertEqual(self.google.requests, [])

    def test_every_login_has_its_own_state(self):
        states = []

        def visit(redirect, state, _):
            states.append(state)
            self.visit(redirect + "/", state=state, error="access_denied")
        for _ in range(2):
            self.login(visit)
            os.unlink(os.path.join(self.folder, "opened"))
        self.assertEqual(len(set(states)), 2)

    def test_waiting_for_the_password_is_not_sync_time(self):
        self.replace(SYNC_LIMIT=1)
        self.flag("slowstore")
        result, _ = self.login(lambda redirect, state, _: self.visit(redirect + "/", state=state, code=CODE))
        self.assertEqual(result["state"], "ok", result)

    def test_denied(self):
        result, _ = self.login(lambda redirect, state, _: self.visit(
            redirect + "/", state=state, error="access_denied"))
        self.assertEqual((result["state"], result["reason"]), ("error", "denied"))

    def test_no_browser(self):
        self.flag("nobrowser")
        self.expect(["login"], "error", "browser", 1)
        os.unlink(os.path.join(self.bin, "xdg-open"))
        self.expect(["login"], "error", "browser", 1)

    def test_without_the_events_permission(self):
        self.google.scope = gcal.LIST_SCOPE
        result, _ = self.login(lambda redirect, state, _: self.visit(redirect + "/", state=state, code=CODE))
        self.assertEqual((result["state"], result["reason"]), ("error", "scope"))
        self.assertNotIn("token", self.vault())

    def test_without_the_list_permission(self):
        self.google.scope = gcal.EVENTS_SCOPE
        self.google.events["primary"] = [[whole_day("a", "2026-12-14", "2026-12-15")]]
        result, _ = self.login(lambda redirect, state, _: self.visit(redirect + "/", state=state, code=CODE))
        self.assertEqual(result["state"], "ok")
        self.assertEqual([(c["name"], c["primary"]) for c in result["calendars"]], [("", True)])
        self.assertEqual(list(self.events()), ["a"])
        self.assertNotIn("/users/me/calendarList", self.google.paths())

    def test_locked_keyring_stops_before_the_browser(self):
        self.flag("locked")
        self.expect(["login"], "locked", code=1)
        self.assertFalse(os.path.exists(os.path.join(self.folder, "opened")))


class Sync(GcalTest):
    def setUp(self):
        super().setUp()
        self.sign_in()

    def test_request(self):
        self.expect(["sync"], "ok")
        kinds = [(method, path) for method, path, _ in self.google.requests]
        self.assertEqual(kinds, [("POST", "/token"), ("GET", "/users/me/calendarList"),
                                 ("GET", f"/calendars/{urllib.parse.quote(MAIL, safe='')}/events")])
        self.assertEqual(self.google.requests[0][2]["grant_type"], "refresh_token")
        query = self.google.requests[2][2]
        self.assertEqual((query["singleEvents"], query["maxAttendees"]), ("true", "1"))
        for private in ("email", "description", "creator", "organizer"):
            self.assertNotIn(private, query["fields"])
        first, last = gcal.window(datetime.date.today())
        self.assertLess(datetime.datetime.fromisoformat(query["timeMin"]), gcal.midnight(first))
        self.assertGreater(datetime.datetime.fromisoformat(query["timeMax"]), gcal.midnight(last))
        self.assertEqual(self.cache()["covers"], {"from": first.isoformat(), "to": last.isoformat()})
        self.assertNotIn("lookup", self.actions())

    def test_window(self):
        date = datetime.date
        self.assertEqual(gcal.window(date(2026, 12, 13)), (date(2026, 10, 1), date(2028, 1, 1)))
        self.assertEqual(gcal.window(date(2026, 1, 31)), (date(2025, 11, 1), date(2027, 2, 1)))
        # Each limit with the offset of its own day.
        self.assertEqual(gcal.midnight(date(2026, 7, 1)).isoformat(), "2026-07-01T00:00:00+02:00")
        self.assertEqual(gcal.midnight(date(2026, 12, 1)).isoformat(), "2026-12-01T00:00:00+01:00")

    def test_calendars_and_pages(self):
        self.google.calendars.append([
            {"id": "work@group.calendar.google.com", "summary": "Work", "backgroundColor": "#ABCDEF",
             "selected": True, "accessRole": "reader"},
            {"id": OTHER_MAIL, "summary": OTHER_MAIL, "backgroundColor": "url(x)", "selected": True,
             "accessRole": "reader"},
            {"id": "busy", "summary": "Busy", "selected": True, "accessRole": "freeBusyReader"}])
        day = "2026-12-14T%02d:00:00+01:00"
        self.google.events = {
            MAIL: [[timed("a", day % 8, day % 9)], [timed("c", day % 10, day % 11)], [timed("e", day % 12, day % 13)]],
            "work@group.calendar.google.com": [[timed("b", day % 9, day % 10)]],
            OTHER_MAIL: [[whole_day("d", "2026-12-14", "2026-12-15")]]}
        result = self.expect(["sync"], "ok")
        self.assertEqual([(c["id"], c["name"], c["color"], c["primary"]) for c in result["calendars"]], [
            ("c0", "", "#16a765", True), ("c1", "Work", "#ABCDEF", False),
            ("c2", "colleague", gcal.DEFAULT_COLOR, False)])
        self.assertEqual([(e["id"], e["calendar"]) for e in self.cache()["events"]],
                         [("d", "c2"), ("a", "c0"), ("b", "c1"), ("c", "c0"), ("e", "c0")])

    def test_notification_reminders(self):
        self.google.reminders = [
            {"method": "popup", "minutes": 15}, {"method": "email", "minutes": 5},
            {"method": "popup", "minutes": 15}, {"method": "popup", "minutes": 50000}]
        self.google.events[MAIL] = [[
            timed("default", "2026-12-14T09:00:00+01:00", "2026-12-14T10:00:00+01:00",
                  reminders={"useDefault": True}),
            timed("override", "2026-12-14T11:00:00+01:00", "2026-12-14T12:00:00+01:00",
                  reminders={"useDefault": False, "overrides": [
                      {"method": "popup", "minutes": 0}, {"method": "popup", "minutes": 30},
                      {"method": "email", "minutes": 2}, {"method": "popup", "minutes": True}]}),
            timed("empty", "2026-12-14T13:00:00+01:00", "2026-12-14T14:00:00+01:00",
                  reminders={"useDefault": False, "overrides": "bad"}),
            timed("none", "2026-12-14T15:00:00+01:00", "2026-12-14T16:00:00+01:00")]]
        self.expect(["sync"], "ok")
        events = self.events()
        self.assertEqual(events["default"]["remind"], [15])
        self.assertEqual(events["override"]["remind"], [0, 30])
        self.assertEqual(events["empty"]["remind"], [])
        self.assertEqual(events["none"]["remind"], [])
        self.assertEqual(events["default"]["calendar"], "c0")

    def test_endless_pages(self):
        self.replace(MAX_PAGES=3)
        self.google.events[MAIL] = [[]] * 5
        self.expect(["sync"], "error", "toobig", 1)
        self.assertFalse(os.path.exists(gcal.cache_path()))

    def test_recurring_with_exception_and_cancelled(self):
        self.google.events[MAIL] = [[
            timed("r_20261201", "2026-12-01T09:00:00+01:00", "2026-12-01T10:00:00+01:00", recurringEventId="r"),
            timed("r_20261208", "2026-12-09T16:00:00+01:00", "2026-12-09T17:00:00+01:00", recurringEventId="r",
                  originalStartTime={"dateTime": "2026-12-08T09:00:00+01:00"}),
            {"id": "r_20261215", "status": "cancelled", "recurringEventId": "r",
             "originalStartTime": {"dateTime": "2026-12-15T09:00:00+01:00"}},
            timed("r_20261222", "2026-12-22T09:00:00+01:00", "2026-12-22T10:00:00+01:00", status="cancelled")]]
        self.expect(["sync"], "ok")
        self.assertEqual({key: event["start"] for key, event in self.events().items()}, {
            "r_20261201": "2026-12-01T09:00:00+01:00", "r_20261208": "2026-12-09T16:00:00+01:00"})

    def test_days_and_offsets(self):
        self.google.events[MAIL] = [[
            whole_day("day", "2026-12-14", "2026-12-15"), whole_day("trip", "2026-12-30", "2027-01-03"),
            whole_day("noend", "2026-12-16", "2026-12-16"),
            timed("night", "2026-12-14T22:00:00+01:00", "2026-12-16T02:00:00+01:00"),
            timed("tokyo", "2026-12-14T09:00:00+09:00", "2026-12-14T10:00:00+09:00"),
            timed("utc", "2026-12-14T09:00:00Z", "2026-12-14T10:00:00Z"),
            timed("bare", "2026-12-14T09:00:00", "2026-12-14T10:00:00"),
            {"id": "broken", "start": {"date": "soon"}}, {"id": "empty"}]]
        self.expect(["sync"], "ok")
        events = self.events()
        self.assertEqual({key: (e["start"], e["end"], e["allDay"]) for key, e in events.items()}, {
            "day": ("2026-12-14", "2026-12-15", True), "trip": ("2026-12-30", "2027-01-03", True),
            "noend": ("2026-12-16", "2026-12-17", True),
            "night": ("2026-12-14T22:00:00+01:00", "2026-12-16T02:00:00+01:00", False),
            "tokyo": ("2026-12-14T09:00:00+09:00", "2026-12-14T10:00:00+09:00", False),
            "utc": ("2026-12-14T09:00:00Z", "2026-12-14T10:00:00Z", False)})
        self.assertEqual(list(events), ["day", "tokyo", "utc", "night", "noend", "trip"])

    def test_what_is_left_out(self):
        at = ("2026-12-14T09:00:00+01:00", "2026-12-14T10:00:00+01:00")
        guest = {"self": True, "email": MAIL}
        self.google.events[MAIL] = [[
            timed("declined", *at, attendees=[{**guest, "responseStatus": "declined"}]),
            timed("accepted", *at, attendees=[{**guest, "responseStatus": "accepted"}],
                  description="private notes", creator={"email": MAIL}, organizer={"email": OTHER_MAIL},
                  location=" Main\nStreet ", hangoutLink="https://meet.google.com/abc-defg-hij",
                  htmlLink="https://www.google.com/calendar/event?eid=abc"),
            timed("links", *at, hangoutLink="https://meet.google.com.evil.example/x", htmlLink="file:///etc/passwd"),
            whole_day("office", "2026-12-14", "2026-12-15", eventType="workingLocation")]]
        self.expect(["sync"], "ok")
        events = self.events()
        self.assertEqual(set(events), {"accepted", "links"})
        self.assertEqual(events["accepted"], {
            "id": "accepted", "calendar": "c0", "title": "accepted", "start": at[0], "end": at[1], "allDay": False,
            "place": "Main Street", "meet": "https://meet.google.com/abc-defg-hij",
            "link": "https://www.google.com/calendar/event?eid=abc", "remind": []})
        self.assertEqual((events["links"]["meet"], events["links"]["link"]), ("", ""))

    def test_file_modes(self):
        os.makedirs(gcal.cache_folder(), 0o755)
        before = os.umask(0)
        self.addCleanup(os.umask, before)
        self.expect(["sync"], "ok")
        self.assertEqual(stat.S_IMODE(os.stat(gcal.cache_folder()).st_mode), 0o700)
        self.assertEqual(sorted(os.listdir(gcal.cache_folder())), ["events.json", "lock"])
        for name in os.listdir(gcal.cache_folder()):
            self.assertEqual(stat.S_IMODE(os.stat(os.path.join(gcal.cache_folder(), name)).st_mode), 0o600)

    def test_a_killed_sync_leaves_nothing_behind(self):
        self.expect(["sync"], "ok")
        open(gcal.cache_path() + ".1.tmp", "w").close()
        self.expect(["sync"], "ok")
        self.assertEqual(sorted(os.listdir(gcal.cache_folder())), ["events.json", "lock"])

    def failing(self, path, answers, state, reason="", requests=None):
        """Syncs well, then badly: the good cache must not change."""
        self.google.events[MAIL] = [[whole_day("kept", "2026-12-14", "2026-12-15")]]
        good = self.expect(["sync"], "ok")
        with open(gcal.cache_path(), "rb") as cached:
            before = cached.read()
        self.google.requests.clear()
        self.google.fail = {path: list(answers)}
        result = self.expect(["sync"], state, reason, 1)
        with open(gcal.cache_path(), "rb") as cached:
            self.assertEqual(cached.read(), before)
        for key in ("syncedAt", "covers", "calendars"):
            self.assertEqual(result[key], good[key])
        if requests is not None:
            self.assertEqual(len([p for p in self.google.paths() if p.startswith(path)]), requests)

    def test_expired(self):
        self.failing("/token", [(400, {"error": "invalid_grant", "error_description": MAIL})], "expired", requests=1)

    def test_client_rejected(self):
        self.failing("/token", [(401, {"error": "deleted_client"})], "error", "client", 1)

    def test_token_refused_by_the_calendar(self):
        self.failing("/users", [api_error(401, "authError")], "expired", requests=1)

    def test_quota(self):
        self.failing("/users", [api_error(403, "rateLimitExceeded")] * 3, "offline", "quota", 3)

    def test_too_many_requests(self):
        self.failing("/calendars", [api_error(429, "rateLimitExceeded")] * 3, "offline", "quota", 3)

    def test_server_trouble(self):
        self.failing("/token", [(503, b"<html>")] * 3, "offline", "server", 3)

    def test_api_disabled(self):
        self.failing("/users", [api_error(403, "accessNotConfigured")], "error", "apidisabled", 1)

    def test_bad_answer(self):
        self.failing("/users", [(200, b"not json")], "error", "badanswer", 1)

    def test_every_calendar_refused(self):
        self.failing("/calendars", [api_error(404, "notFound")], "error", "api", 1)

    def test_large_answer(self):
        self.replace(MAX_BYTES=4096)
        self.failing("/users", [(200, b"x" * 5000)], "error", "toobig", 1)

    def test_cache_too_large_to_read_back(self):
        self.google.events[MAIL] = [[whole_day("kept", "2026-12-14", "2026-12-15")]]
        good = self.expect(["sync"], "ok")
        self.replace(MAX_BYTES=4096)
        self.google.events[MAIL] = [[whole_day(f"e{page}-{n}", "2026-12-14", "2026-12-15") for n in range(15)]
                                    for page in range(3)]
        result = self.expect(["sync"], "error", "toobig", 1)
        self.assertEqual(result["syncedAt"], good["syncedAt"])
        self.assertEqual(list(self.events()), ["kept"])

    def test_not_a_list(self):
        for path, body in (("/users", {}), ("/calendars", {}), ("/calendars", {"items": None}),
                           ("/calendars", {"kind": "calendar#calendarList"}),
                           ("/calendars", {"kind": "calendar#events", "items": {}})):
            with self.subTest(path=path, body=body):
                self.google.fail = {}
                self.failing(path, [(200, body, ())], "error", "badanswer", 1)

    def test_empty_list_without_items(self):
        self.google.events[MAIL] = [[whole_day("gone", "2026-12-14", "2026-12-15")]]
        self.expect(["sync"], "ok")
        self.google.fail = {"/calendars": [(200, {"kind": "calendar#events"}, ())]}
        self.expect(["sync"], "ok")
        self.assertEqual(self.events(), {})
        self.assertIn("kind", self.google.requests[-1][2]["fields"].split(","))

    def test_redirects_are_not_followed(self):
        trap = Google()
        threading.Thread(target=trap.serve_forever, kwargs={"poll_interval": 0.02}, daemon=True).start()
        self.addCleanup(trap.server_close)
        self.addCleanup(trap.shutdown)
        for path, status in (("/users", 302), ("/calendars", 301), ("/token", 307), ("/token", 308)):
            with self.subTest(path=path, status=status):
                self.google.fail = {}
                self.failing(path, [(status, b"", [("Location", trap.url + "/users/me/calendarList")])],
                             "error", "redirect", 1)
        self.assertEqual(trap.requests, [])

    def test_retries_then_works(self):
        self.google.fail = {"/token": [(500, b"")], "/users": [api_error(429, "x"), api_error(403, "userRateLimitExceeded")]}
        self.expect(["sync"], "ok")

    def test_one_calendar_refused(self):
        self.google.calendars[0].append({"id": "gone", "summary": "Gone", "selected": True, "accessRole": "reader"})
        self.google.fail = {"/calendars/gone": [api_error(404, "notFound")]}
        result = self.expect(["sync"], "ok")
        self.assertEqual([c["loaded"] for c in result["calendars"]], [True, False])

    def test_offline_keeps_the_cache(self):
        self.google.events[MAIL] = [[whole_day("kept", "2026-12-14", "2026-12-15")]]
        good = self.expect(["sync"], "ok")
        with socket.socket() as closed:
            closed.bind(("127.0.0.1", 0))
            self.replace(TOKEN_URL=f"http://127.0.0.1:{closed.getsockname()[1]}/token")
            result = self.expect(["sync"], "offline", "network", 1)
        self.assertEqual(result["syncedAt"], good["syncedAt"])
        self.assertEqual(list(self.events()), ["kept"])

    def test_time_limit(self):
        self.replace(SYNC_LIMIT=0)
        self.expect(["sync"], "offline", "network", 1)

    def test_cache_cannot_be_written(self):
        open(self.cache_home, "w").close()
        self.expect(["sync"], "error", "cache", 1)
        self.assertEqual(self.google.requests, [])

    def test_waits_for_another_sync(self):
        done = []
        with gcal.cache_lock():
            other = threading.Thread(target=lambda: done.append(gcal.sync(False)))
            other.start()
            time.sleep(0.5)
            self.assertEqual((done, self.google.requests), ([], []))
            gcal.write_cache({"version": 1, "syncedAt": 5, "covers": None, "calendars": [], "events": []})
        other.join()
        self.assertEqual((done[0]["state"], self.google.requests), ("ok", []))

    def test_gives_up_waiting(self):
        self.replace(LOCK_WAIT=0.2)
        with gcal.cache_lock():
            self.expect(["sync"], "error", "busy", 1)


class Keyring(GcalTest):
    def test_locked(self):
        self.sign_in()
        self.expect(["sync"], "ok")
        self.flag("locked")
        self.google.requests.clear()
        result = self.expect(["sync"], "locked", code=1)
        self.assertEqual(len(result["calendars"]), 1)
        self.expect(["status"], "locked")
        self.assertEqual(self.google.requests, [])
        # Nothing so far may have opened the unlock dialog.
        self.assertEqual(set(self.actions()), {"search"})

        self.expect(["sync", "--ask"], "locked", code=1)        # dismissed
        self.assertEqual(self.actions().count("lookup"), 1)
        self.flag("password")
        self.expect(["sync", "--ask"], "ok")
        self.expect(["sync"], "ok")

    def test_no_bus(self):
        self.sign_in()
        self.flag("nobus")
        for args in (["sync"], ["sync", "--ask"], ["login"], ["setup", self.download()]):
            self.expect(args, "nokeyring", code=1)
        self.expect(["status"], "nokeyring")

    def test_no_secret_tool(self):
        os.unlink(os.path.join(self.bin, "secret-tool"))
        self.expect(["setup", self.download()], "nokeyring", code=1)
        self.expect(["status"], "nokeyring")
        self.assertFalse(os.path.exists(self.cache_home))

    def test_damaged_entries(self):
        self.sign_in()
        path = os.path.join(self.folder, "vault")
        with open(path) as vault:
            entries = json.load(vault)
        entries["service island-shell-calendar kind token"] = "garbage"
        with open(path, "w") as vault:
            json.dump(entries, vault)
        self.expect(["status"], "signedout")


class Disconnect(GcalTest):
    def setUp(self):
        super().setUp()
        self.sign_in()
        self.expect(["sync"], "ok")
        self.google.requests.clear()

    def test_disconnect(self):
        result = self.expect(["disconnect"], "signedout")
        self.assertEqual(result["calendars"], [])
        self.assertEqual(self.google.requests, [("POST", "/revoke", {"token": REFRESH})])
        self.assertEqual(set(self.vault()), {"client"})
        self.assertEqual(os.listdir(gcal.cache_folder()), ["lock"])
        self.expect(["disconnect"], "signedout")                # nothing left to do

    def test_forget(self):
        self.expect(["disconnect", "--forget"], "unset")
        self.assertEqual(self.vault(), {})

    def test_already_revoked(self):
        self.google.fail = {"/revoke": [(400, {"error": "invalid_token"})]}
        self.expect(["disconnect"], "signedout")

    def test_revocation_fails(self):
        with socket.socket() as closed:
            closed.bind(("127.0.0.1", 0))
            self.replace(REVOKE_URL=f"http://127.0.0.1:{closed.getsockname()[1]}/revoke")
            self.expect(["disconnect"], "signedout", "notrevoked")
        self.assertEqual(set(self.vault()), {"client"})
        self.assertFalse(os.path.exists(gcal.cache_path()))

    def test_revokes_even_if_the_keyring_keeps_the_token(self):
        self.flag("stuck")
        self.expect(["disconnect"], "error", "keyring", 1)
        self.assertEqual(self.google.requests, [("POST", "/revoke", {"token": REFRESH})])
        self.assertFalse(os.path.exists(gcal.cache_path()))

    def test_locked(self):
        self.flag("locked")
        self.expect(["disconnect"], "locked", code=1)
        self.assertFalse(os.path.exists(gcal.cache_path()))
        self.assertIn("token", self.vault())
        self.flag("password")
        self.expect(["disconnect", "--ask"], "signedout")
        self.assertNotIn("token", self.vault())


class Program(GcalTest):
    def launch(self, *args, **env):
        done = subprocess.run([sys.executable, "-I", SCRIPT, *args], capture_output=True, text=True,
                              timeout=30, env={**os.environ, **env})
        self.output += done.stdout + done.stderr
        self.assertEqual(done.stderr, "")
        return json.loads(done.stdout), done.returncode

    def test_as_a_program(self):
        result, code = self.launch("setup", self.download(), LC_ALL="C")
        self.assertEqual((result["state"], code), ("signedout", 0))
        self.assertEqual(self.launch("status")[0]["state"], "signedout")
        self.assertEqual(self.launch("sync")[1], 1)

    def test_endpoints_are_constant(self):
        self.assertEqual({urllib.parse.urlsplit(url)[:2] for url in REAL.values()}, {
            ("https", "accounts.google.com"), ("https", "oauth2.googleapis.com"), ("https", "www.googleapis.com")})
        with open(SCRIPT, encoding="utf-8") as source:
            text = source.read()
        self.assertEqual(re.findall(r"environ(?:\.get\(|\[)\"(\w+)\"", text), ["XDG_CACHE_HOME"])
        self.assertNotIn("getenv", text)


if __name__ == "__main__":
    unittest.main()
