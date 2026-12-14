#!/usr/bin/env -S python3 -I
"""Read Google Calendar into a local cache for the island. Read only.

    gcal.py setup FILE                      keep the OAuth client downloaded from Google
    gcal.py login [--ask]                   sign in with the browser, then sync
    gcal.py sync [--ask]                    bring the cache up to date
    gcal.py status                          what is known locally, without network
    gcal.py disconnect [--ask] [--forget]   revoke and delete the token and the cache;
                                            --forget deletes the client too

Only --ask may make the keyring show its unlock dialog; without it a locked
keyring answers `locked`. (`setup` writes to the keyring, which may ask too.)

The client and the refresh token live in the keyring (secret-tool) and nowhere
else; the access token only in memory. No secret, account address or server
answer is ever printed or written to a file. One exception: an event's `link`
is kept as Google sends it, and its `eid` may carry an email address, encoded.
It is never printed, only written to the cache, which is 0600.

OUTPUT: always one line of JSON on stdout, with every field present:

    {"state": "ok", "reason": "", "message": "Calendar is up to date.",
     "syncedAt": 1797152400000,
     "covers": {"from": "2026-10-01", "to": "2028-01-01"},
     "calendars": [{"id": "c0", "name": "Work", "color": "#16a765",
                    "primary": false, "loaded": true}]}

  state      unset       no client: `setup` is needed
             signedout   client, but nobody signed in: `login`
             ok          signed in, and the command did its job
             offline     network, quota or server trouble: try later
             expired     Google no longer accepts the token: `login`
             locked      the keyring is locked: repeat with --ask
             nokeyring   no secret-tool, or no keyring answering
             error       anything else, see `reason`
  reason     "" or one of:
             network, server, quota                        (offline)
             denied, timeout, scope, browser               (login)
             badfile, notdesktop                           (setup)
             apidisabled  the Calendar API is off in the user's project
             client       Google rejects the client itself
             notrevoked   disconnected, but Google could not be told
             redirect, toobig, badanswer, api, busy, cache, keyring, usage,
             internal
  message    fixed English text, for a terminal
  syncedAt, covers, calendars: copied from the cache whatever the state is;
             null, null and [] without a cache.

Exit status: 0 when the command did what was asked, 1 otherwise.

CACHE: ${XDG_CACHE_HOME:-~/.cache}/island-shell/calendar/events.json, UTF-8,
replaced whole by each successful sync and left alone by a failed one:

    {"version": 1,
     "syncedAt": 1797152400000,            milliseconds since 1970
     "covers": {"from": "2026-10-01",      first day loaded
                "to": "2028-01-01"},       first day NOT loaded
     "calendars": [...],                   as in the output
     "events": [{"id": "abc",              unique only within its calendar
                 "calendar": "c0",         id in `calendars`
                 "title": "Dentist",       "" when Google gives none
                 "start": "2026-12-14T09:30:00+01:00",
                 "end": "2026-12-14T10:00:00+01:00",
                 "allDay": false,
                 "place": "",
                 "meet": "",               https://meet.google.com/... or ""
                 "link": "",               the event in Google Calendar, or ""
                 "remind": [10]}]}         minutes before it of its notifications

  All-day events have "YYYY-MM-DD" in start and end, and the end is EXCLUSIVE:
  a one-day event on the 14th ends on the 15th. They are days, not instants:
  never give them a time zone. Timed events keep the offset Google sent.
  Events are sorted by start, all-day ones first. Some may fall a day outside
  `covers`. Calendar ids are only good within one file. `name` is "" for a
  main calendar named after the account's address; `loaded` is false when
  Google refused that one calendar, so its days are unknown, not free.
"""

import base64
import contextlib
import datetime
import fcntl
import hashlib
import hmac
import http.client
import http.server
import json
import os
import random
import re
import secrets
import socketserver
import subprocess
import sys
import threading
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request

# Constant on purpose: no argument or variable may send a token elsewhere.
AUTH_URL = "https://accounts.google.com/o/oauth2/v2/auth"
TOKEN_URL = "https://oauth2.googleapis.com/token"
REVOKE_URL = "https://oauth2.googleapis.com/revoke"
API_URL = "https://www.googleapis.com/calendar/v3"

EVENTS_SCOPE = "https://www.googleapis.com/auth/calendar.events.readonly"
LIST_SCOPE = "https://www.googleapis.com/auth/calendar.calendarlist.readonly"

USER_AGENT = "island-shell/1.0"
TIMEOUT = 10                    # one network operation
SYNC_LIMIT = 60                 # a whole sync
LOCK_WAIT = 75                  # longer than a sync, so waiting for one works
LOGIN_LIMIT = 180
KEYRING_WAIT = 10
PROMPT_WAIT = 120               # someone is typing a password
RETRIES = 2
RETRY_WAIT = 1.0
MAX_BYTES = 16 * 1024 * 1024
MAX_PAGES = 20
MAX_EVENTS = 20000
MAX_TEXT = 300

MONTHS_BACK, MONTHS_AHEAD = 2, 12
CACHE_VERSION = 1
DEFAULT_COLOR = "#4285f4"
QUOTA = {"rateLimitExceeded", "userRateLimitExceeded", "quotaExceeded",
         "dailyLimitExceeded", "RATE_LIMIT_EXCEEDED"}
MEET_LINKS = ("https://meet.google.com/",)
EVENT_LINKS = ("https://www.google.com/calendar/", "https://calendar.google.com/")
ADDRESS = re.compile(r"([^\s@<>()]+)@[^\s@<>()]+\.[^\s@<>()]+")

STATE_MESSAGES = {
    "unset": "No Google client yet: run setup with the downloaded file.",
    "signedout": "Not signed in.",
    "ok": "Signed in.",
    "offline": "Google cannot be reached now.",
    "expired": "The session has ended: sign in again.",
    "locked": "The keyring is locked.",
    "nokeyring": "No keyring available: secret-tool and a running Secret Service are needed.",
    "error": "Something went wrong.",
}
REASON_MESSAGES = {
    "quota": "Google asks to slow down.",
    "server": "Google is having trouble.",
    "denied": "Access was not granted.",
    "timeout": "Nobody answered in the browser in time.",
    "scope": "Permission to see the events was not granted: sign in again and tick it.",
    "browser": "The browser could not be opened.",
    "badfile": "That is not a client file downloaded from Google.",
    "notdesktop": "That client is not of the Desktop app type.",
    "apidisabled": "The Google Calendar API is not enabled in your project.",
    "client": "Google does not accept this client: run setup with a new one.",
    "notrevoked": "Disconnected here, but Google could not be told: remove the access in your Google account.",
    "redirect": "Google answered with a redirect, which was not followed.",
    "toobig": "The calendar is too large.",
    "badanswer": "Google's answer could not be understood.",
    "api": "Google refused the request.",
    "busy": "Another sync is taking too long.",
    "cache": "The cache cannot be written.",
    "keyring": "The keyring did not do what was asked.",
    "usage": "Usage: gcal.py setup FILE | login [--ask] | sync [--ask] | status | "
             "disconnect [--ask] [--forget]",
}


class Failure(Exception):
    """Ends the command with this state. Never carries data from outside."""

    def __init__(self, state: str, reason: str = ""):
        super().__init__(state)
        self.state, self.reason = state, reason


class Refused(Exception):
    """Google said no, and asking again would not help."""

    def __init__(self, status: int, words: set):
        super().__init__(status)
        self.status, self.words = status, words


# --- Keyring ---------------------------------------------------------------

def secret_tool(action: str, *args, secret: str = "", wait: float = KEYRING_WAIT):
    try:
        # Secrets go through pipes only: arguments are visible to every user.
        return subprocess.run(["secret-tool", action, *args], input=secret.encode(),
                              capture_output=True, timeout=wait,
                              env={**os.environ, "LC_ALL": "C"})
    except subprocess.TimeoutExpired:
        raise Failure("locked" if action in ("lookup", "store") else "nokeyring") from None
    except OSError:
        raise Failure("nokeyring") from None


def attributes(kind: str) -> tuple:
    return ("service", "island-shell-calendar", "kind", kind)


def read_secret(kind: str, ask: bool = False):
    """The stored dict, or None when there is none.

    `search` never opens a dialog, but mixes the secret with the item's
    details: ours is one line of JSON, so its line is easy to tell.
    """
    found = secret_tool("search", *attributes(kind))
    listing = found.stdout.decode("utf-8", "replace")
    complaint = found.stderr.decode("utf-8", "replace").strip()
    values = [line[9:] for line in listing.split("\n")
              if line.startswith("secret = ") and line[9:].strip()]
    if values:
        return parse_secret(values[0])
    # An item without its secret is a locked one.
    locked = bool(listing.strip()) or "locked" in complaint.lower()
    # A missing item is silent; a complaint means nobody answered.
    if not locked and found.returncode and complaint:
        raise Failure("nokeyring")
    if ask:
        # Also when nothing was listed: some keyrings hide what is locked.
        answer = secret_tool("lookup", *attributes(kind), wait=PROMPT_WAIT)
        if answer.returncode == 0 and answer.stdout.strip():
            return parse_secret(answer.stdout.decode("utf-8", "replace"))
    if locked:
        raise Failure("locked")
    return None


def parse_secret(text: str):
    try:
        value = json.loads(text)
    except ValueError:
        return None
    return value if isinstance(value, dict) else None


def store_secret(kind: str, value: dict) -> None:
    done = secret_tool("store", f"--label=Island calendar ({kind})", *attributes(kind),
                       secret=json.dumps(value), wait=PROMPT_WAIT)
    if done.returncode:
        read_secret(kind)       # says whether it is locked or not there
        # With nothing stored no lock shows: a dismissed dialog says so, or nothing.
        complaint = done.stderr.decode("utf-8", "replace").strip().lower()
        if not complaint or "locked" in complaint or "dismiss" in complaint:
            raise Failure("locked")
        raise Failure("error", "keyring")


def erase_secret(kind: str) -> None:
    secret_tool("clear", *attributes(kind))
    # `clear` skips locked items, so look instead of trusting its status.
    if read_secret(kind) is not None:
        raise Failure("error", "keyring")


def credentials(ask: bool = False) -> tuple:
    client = read_secret("client", ask)
    if not client or not isinstance(client.get("client_id"), str):
        raise Failure("unset")
    token = read_secret("token", ask)
    # A token only works with the client it was given to.
    if (not token or not isinstance(token.get("refresh_token"), str)
            or token.get("client_id") != client["client_id"]):
        raise Failure("signedout")
    return client, token


def local_state() -> str:
    try:
        credentials()
    except Failure as failure:
        return failure.state
    return "ok"


# --- Cache -----------------------------------------------------------------

def cache_folder() -> str:
    base = os.environ.get("XDG_CACHE_HOME") or ""
    if not os.path.isabs(base):
        base = os.path.join(os.path.expanduser("~"), ".cache")
    return os.path.join(base, "island-shell", "calendar")


def cache_path() -> str:
    return os.path.join(cache_folder(), "events.json")


def make_folder() -> None:
    folder = cache_folder()
    os.makedirs(os.path.dirname(folder), exist_ok=True)
    with contextlib.suppress(FileExistsError):
        os.mkdir(folder, 0o700)
    os.chmod(folder, 0o700)


@contextlib.contextmanager
def cache_lock():
    """One sync at a time. Yields whether another one had to be waited for."""
    try:
        make_folder()
        lock = os.open(os.path.join(cache_folder(), "lock"), os.O_RDWR | os.O_CREAT, 0o600)
    except OSError:
        raise Failure("error", "cache") from None
    try:
        waited, limit = False, time.monotonic() + LOCK_WAIT
        while True:
            try:
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except BlockingIOError:
                if time.monotonic() >= limit:
                    raise Failure("error", "busy") from None
                waited = True
                time.sleep(0.1)
        yield waited
    finally:
        os.close(lock)


def read_cache():
    try:
        with open(cache_path(), "rb") as cached:
            body = cached.read(MAX_BYTES + 1)
        data = json.loads(body) if len(body) <= MAX_BYTES else None
    except (OSError, ValueError):
        return None
    if not isinstance(data, dict) or data.get("version") != CACHE_VERSION:
        return None
    return data


def remove_partials() -> None:
    """Left by a killed sync. Call with the lock held: nobody is writing."""
    with contextlib.suppress(OSError):
        for name in os.listdir(cache_folder()):
            if name.endswith(".tmp"):
                os.unlink(os.path.join(cache_folder(), name))


def write_cache(data: dict) -> None:
    partial = f"{cache_path()}.{os.getpid()}.tmp"
    try:
        remove_partials()
        body = json.dumps(data, ensure_ascii=False, separators=(",", ":")).encode()
        if len(body) > MAX_BYTES:       # read_cache would not take it
            raise Failure("error", "toobig")
        handle = os.open(partial, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
        with os.fdopen(handle, "wb") as cached:
            cached.write(body)
            cached.flush()
            os.fsync(handle)
        os.replace(partial, cache_path())
    except OSError:
        with contextlib.suppress(OSError):
            os.unlink(partial)
        raise Failure("error", "cache") from None


def remove_cache() -> None:
    remove_partials()
    try:
        os.unlink(cache_path())
    except FileNotFoundError:
        pass
    except OSError:
        raise Failure("error", "cache") from None


# --- Google ----------------------------------------------------------------

class NoRedirect(urllib.request.HTTPRedirectHandler):
    """urllib would carry the bearer token to wherever it is sent."""

    def redirect_request(self, *_):
        return None


OPENER = urllib.request.build_opener(NoRedirect)


def error_words(body: bytes) -> set:
    """The machine-readable reasons in an error answer; nothing else leaves it."""
    try:
        error = json.loads(body).get("error")
    except (ValueError, AttributeError):
        return set()
    if isinstance(error, str):
        return {error}
    if not isinstance(error, dict):
        return set()
    words = set()
    for key in ("errors", "details"):
        entries = error.get(key)
        for entry in entries if isinstance(entries, list) else []:
            if isinstance(entry, dict) and isinstance(entry.get("reason"), str):
                words.add(entry["reason"])
    return words


class Google:
    """One conversation with Google: an access token and a time limit."""

    def __init__(self):
        self.restart_clock()
        self.access, self.scopes = "", set()

    def restart_clock(self) -> None:
        self.deadline = time.monotonic() + SYNC_LIMIT

    def time_left(self) -> float:
        left = self.deadline - time.monotonic()
        if left <= 0:
            raise Failure("offline", "network")
        return min(TIMEOUT, left)

    def read(self, response) -> bytes:
        body = b""
        while True:
            self.time_left()    # a trickle of bytes never trips the socket's timeout
            chunk = response.read1(65536)
            if not chunk:
                if getattr(response, "length", None):
                    raise Failure("offline", "network")     # cut short
                return body
            body += chunk
            if len(body) > MAX_BYTES:
                raise Failure("error", "toobig")

    def once(self, request) -> tuple:
        try:
            try:
                with OPENER.open(request, timeout=self.time_left()) as response:
                    return response.status, self.read(response)
            except urllib.error.HTTPError as error:
                with error:
                    return error.code, self.read(error)
        except (OSError, http.client.HTTPException):
            raise Failure("offline", "network") from None

    def request(self, url: str, form=None, retries: int = RETRIES) -> bytes:
        """GET with the access token, or POST `form` to the sign-in service."""
        headers = {"User-Agent": USER_AGENT, "Accept": "application/json"}
        data = None
        if form is None:
            headers["Authorization"] = "Bearer " + self.access
        else:
            data = urllib.parse.urlencode(form).encode()
        attempt = 0
        while True:
            status, body = self.once(urllib.request.Request(url, data=data, headers=headers))
            if 200 <= status < 300:
                return body
            if 300 <= status < 400:
                raise Failure("error", "redirect")
            words = error_words(body)
            slow_down = status == 429 or (status == 403 and words & QUOTA)
            if not slow_down and status < 500:
                raise Refused(status, words)
            if attempt >= retries:
                raise Failure("offline", "quota" if slow_down else "server")
            time.sleep(RETRY_WAIT * (2 ** attempt + random.random()))
            attempt += 1

    @staticmethod
    def parse(body: bytes) -> dict:
        try:
            answer = json.loads(body)
        except ValueError:
            answer = None
        if not isinstance(answer, dict):
            raise Failure("error", "badanswer")
        return answer

    def accept(self, answer: dict, scopes=()) -> None:
        if not isinstance(answer.get("access_token"), str):
            raise Failure("error", "badanswer")
        self.access = answer["access_token"]
        granted = answer.get("scope")
        self.scopes = set(granted.split()) if isinstance(granted, str) else set(scopes)
        if EVENTS_SCOPE not in self.scopes:
            raise Failure("error", "scope")

    def exchange(self, client: dict, code: str, verifier: str, redirect: str) -> dict:
        """Trade the browser's code for tokens; returns the keyring entry."""
        form = {**client_form(client), "grant_type": "authorization_code", "code": code,
                "code_verifier": verifier, "redirect_uri": redirect}
        try:
            # A code works once, so this is not tried again.
            answer = self.parse(self.request(TOKEN_URL, form, retries=0))
        except Refused as refused:
            raise client_failure(refused) from None
        self.accept(answer)
        if not isinstance(answer.get("refresh_token"), str):
            raise Failure("error", "badanswer")
        return {"client_id": client["client_id"], "refresh_token": answer["refresh_token"],
                "scopes": sorted(self.scopes)}

    def refresh(self, client: dict, token: dict) -> None:
        form = {**client_form(client), "grant_type": "refresh_token",
                "refresh_token": token["refresh_token"]}
        try:
            answer = self.parse(self.request(TOKEN_URL, form))
        except Refused as refused:
            if "invalid_grant" in refused.words:
                raise Failure("expired") from None
            raise client_failure(refused) from None
        self.accept(answer, token.get("scopes") or ())

    def revoke(self, refresh_token: str) -> bool:
        try:
            self.request(REVOKE_URL, {"token": refresh_token})
        except Refused as refused:
            return "invalid_token" in refused.words     # it was dead already
        except Failure:
            return False
        return True

    def pages(self, path: str, params: dict):
        kind = "calendar#calendarList" if path == "users/me/calendarList" else "calendar#events"
        self.defaults = []
        for _ in range(MAX_PAGES):
            try:
                page = self.parse(self.request(f"{API_URL}/{path}?{urllib.parse.urlencode(params)}"))
            except Refused as refused:
                if refused.status == 401:
                    raise Failure("expired") from None
                if refused.words & {"accessNotConfigured", "SERVICE_DISABLED"}:
                    raise Failure("error", "apidisabled") from None
                if refused.words & {"insufficientPermissions", "ACCESS_TOKEN_SCOPE_INSUFFICIENT"}:
                    raise Failure("error", "scope") from None
                raise
            items = page.get("items")
            # Those of the calendar, for its events that have none of their own.
            self.defaults = reminder_minutes(page.get("defaultReminders")) or self.defaults
            if items is None and "items" not in page and page.get("kind") == kind:
                items = []
            # Anything else taken for an empty list would look like free days.
            if not isinstance(items, list):
                raise Failure("error", "badanswer")
            for item in items:
                if isinstance(item, dict):
                    yield item
            following = page.get("nextPageToken")
            if not following:
                return
            params = {**params, "pageToken": following}
        # Half a calendar would look like free days.
        raise Failure("error", "toobig")


def client_form(client: dict) -> dict:
    form = {"client_id": client["client_id"]}
    if client.get("client_secret"):
        form["client_secret"] = client["client_secret"]
    return form


def client_failure(refused: Refused) -> Failure:
    rejected = refused.words & {"invalid_client", "unauthorized_client", "deleted_client"}
    return Failure("error", "client" if rejected else "api")


# --- Calendars and events --------------------------------------------------

def clean(value) -> str:
    """One line of plain text, of a sane length."""
    if not isinstance(value, str):
        return ""
    value = "".join(" " if unicodedata.category(c) in ("Cc", "Cs") else c for c in value)
    return " ".join(value.split())[:MAX_TEXT]


def safe_link(value, prefixes: tuple) -> str:
    return value if isinstance(value, str) and value.startswith(prefixes) and clean(value) == value else ""


def month_start(day: datetime.date, months: int) -> datetime.date:
    index = day.year * 12 + day.month - 1 + months
    return datetime.date(index // 12, index % 12 + 1, 1)


def window(day: datetime.date) -> tuple:
    """First day to load and first one not to, on month limits."""
    return month_start(day, -MONTHS_BACK), month_start(day, MONTHS_AHEAD + 1)


def midnight(day: datetime.date) -> datetime.datetime:
    """Local, with the offset of that day: it changes along the year."""
    return datetime.datetime(day.year, day.month, day.day).astimezone()


def calendar_name(entry: dict) -> str:
    """Google names calendars after their owner's address, which stays out of the cache."""
    name = clean(entry.get("summaryOverride")) or clean(entry.get("summary"))
    if entry.get("primary") is True and ADDRESS.fullmatch(name):
        return ""
    return ADDRESS.sub(r"\1", name)


def reminder_minutes(value) -> list:
    """Popup reminder offsets only; ignore malformed API values."""
    if not isinstance(value, list):
        return []
    return sorted({item["minutes"] for item in value if isinstance(item, dict)
                   and item.get("method") == "popup"
                   and isinstance(item.get("minutes"), int)
                   and not isinstance(item.get("minutes"), bool)
                   and 0 <= item["minutes"] <= 40320})


def list_calendars(google: Google) -> list:
    """(Google's id, what the island gets to know) of each calendar shown."""
    if LIST_SCOPE not in google.scopes:
        return [("primary", {"id": "c0", "name": "", "color": DEFAULT_COLOR,
                             "primary": True, "loaded": True})]
    found = []
    for entry in google.pages("users/me/calendarList", {
            "minAccessRole": "reader", "maxResults": 250,
            "fields": "kind,nextPageToken,items(id,summary,summaryOverride,backgroundColor,"
                      "selected,primary,accessRole)"}):
        if (entry.get("selected") is not True or not isinstance(entry.get("id"), str)
                or entry.get("accessRole") == "freeBusyReader"):
            continue
        color = entry.get("backgroundColor")
        if not isinstance(color, str) or not re.fullmatch(r"#[0-9a-fA-F]{6}", color):
            color = DEFAULT_COLOR
        # Numbered, because the real id is often somebody's address.
        found.append((entry["id"], {"id": f"c{len(found)}", "name": calendar_name(entry),
                                    "color": color, "primary": entry.get("primary") is True,
                                    "loaded": True}))
    return found


def read_moment(value):
    """(text, all day, moment to sort by) of an event's start or end, or None."""
    if not isinstance(value, dict):
        return None
    try:
        if isinstance(value.get("date"), str):
            day = datetime.date.fromisoformat(value["date"])
            return day.isoformat(), True, midnight(day)
        moment = datetime.datetime.fromisoformat(value["dateTime"].replace("Z", "+00:00"))
    except (KeyError, AttributeError, ValueError, OverflowError):
        return None
    return (value["dateTime"], False, moment) if moment.tzinfo else None


def read_event(item: dict, calendar: str, defaults: list):
    """(moment to sort by, event), or None when it is not to be shown."""
    if item.get("status") == "cancelled" or item.get("eventType") == "workingLocation":
        return None
    attendees = item.get("attendees")
    for guest in attendees if isinstance(attendees, list) else []:
        if isinstance(guest, dict) and guest.get("self") and guest.get("responseStatus") == "declined":
            return None
    start, end = read_moment(item.get("start")), read_moment(item.get("end"))
    if not start:
        return None
    text, all_day, moment = start
    if not end or end[1] != all_day or end[2] < moment:
        end = start
    if all_day and end[0] == text:
        end = ((datetime.date.fromisoformat(text) + datetime.timedelta(days=1)).isoformat(),)
    own = item.get("reminders")
    own = own if isinstance(own, dict) else {}
    remind = defaults if own.get("useDefault") is True else reminder_minutes(own.get("overrides"))
    return (moment, not all_day), {
        "id": clean(item.get("id")), "calendar": calendar, "title": clean(item.get("summary")),
        "start": text, "end": end[0], "allDay": all_day, "place": clean(item.get("location")),
        "meet": safe_link(item.get("hangoutLink"), MEET_LINKS),
        "link": safe_link(item.get("htmlLink"), EVENT_LINKS), "remind": remind}


def update(google: Google) -> None:
    """Load the whole window and replace the cache, or leave it as it was."""
    synced_at = int(time.time() * 1000)
    first, last = window(datetime.date.today())
    # A day more on each side: a calendar in another time zone starts its
    # days at another moment.
    margin = datetime.timedelta(days=1)
    params = {
        "singleEvents": "true", "orderBy": "startTime", "maxResults": 2500, "maxAttendees": 1,
        "timeMin": midnight(first - margin).isoformat(),
        "timeMax": midnight(last + margin).isoformat(),
        "fields": "kind,nextPageToken,defaultReminders(method,minutes),items(id,status,eventType,summary,location,start,end,"
                  "hangoutLink,htmlLink,attendees(self,responseStatus),"
                  "reminders(useDefault,overrides(method,minutes)))"}

    calendars, events = [], []
    try:
        listed = list_calendars(google)
    except Refused:
        raise Failure("error", "api") from None
    for google_id, calendar in listed:
        found = []
        try:
            for item in google.pages(f"calendars/{urllib.parse.quote(google_id, safe='')}/events", params):
                event = read_event(item, calendar["id"], google.defaults)
                if event:
                    found.append(event)
                    if len(events) + len(found) > MAX_EVENTS:
                        raise Failure("error", "toobig")
        except Refused as refused:
            # One shared calendar that went away must not hide the others.
            if refused.status not in (403, 404):
                raise Failure("error", "api") from None
            calendar["loaded"], found = False, []
        calendars.append(calendar)
        events += found
    if calendars and not any(calendar["loaded"] for calendar in calendars):
        raise Failure("error", "api")

    events.sort(key=lambda event: event[0])
    write_cache({"version": CACHE_VERSION, "syncedAt": synced_at,
                 "covers": {"from": first.isoformat(), "to": last.isoformat()},
                 "calendars": calendars, "events": [event for _, event in events]})


# --- Signing in ------------------------------------------------------------

PAGE = """<!doctype html><meta charset="utf-8"><title>Island</title>
<body style="font:18px sans-serif;text-align:center;margin-top:20vh"><p>{}</p>"""


class Callback(http.server.ThreadingHTTPServer):
    """Waits on 127.0.0.1 for the browser to come back from Google.

    Threads, because browsers open spare connections that would block it.
    """

    daemon_threads = True
    block_on_close = False

    def __init__(self, state: str):
        super().__init__(("127.0.0.1", 0), CallbackHandler)
        self.state, self.answer = state, None
        self.claim, self.done = threading.Lock(), threading.Event()

    def server_bind(self):
        # The default also looks the host's name up, which may ask a DNS server.
        socketserver.TCPServer.server_bind(self)
        self.server_name, self.server_port = self.server_address[:2]

    def handle_error(self, *_):
        pass    # the default prints the request, which carries the code


class CallbackHandler(http.server.BaseHTTPRequestHandler):
    timeout = 10

    def log_message(self, *_):
        pass    # likewise

    def do_GET(self):
        url = urllib.parse.urlsplit(self.path)
        query = urllib.parse.parse_qs(url.query)
        server = self.server
        state = query.get("state", [])
        valid = (url.path == "/" and len(state) == 1
                 and hmac.compare_digest(state[0].encode("utf-8", "replace"), server.state.encode())
                 and len(query.get("code", []) + query.get("error", [])) == 1)
        # Only the first valid answer counts. Any other is ignored instead of
        # ending the wait, or every local program could spoil the sign-in.
        with server.claim:
            valid = valid and server.answer is None
            if valid:
                server.answer = query
        self.reply(valid)
        if valid:
            server.done.set()

    def reply(self, valid: bool) -> None:
        text = "The island has Google's answer. You can close this tab." if valid else "Nothing here."
        body = PAGE.format(text).encode()
        with contextlib.suppress(OSError):
            self.send_response(200 if valid else 400)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("Referrer-Policy", "no-referrer")
            self.end_headers()
            self.wfile.write(body)


def ask_browser(client: dict) -> tuple:
    """Returns (code, PKCE verifier, redirect address)."""
    state, verifier = secrets.token_urlsafe(32), secrets.token_urlsafe(64)
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=")
    try:
        server = Callback(state)
    except OSError:
        raise Failure("error", "browser") from None
    with server:
        redirect = f"http://127.0.0.1:{server.server_address[1]}"
        # prompt=consent shows the tick boxes again to who left one out.
        url = AUTH_URL + "?" + urllib.parse.urlencode({
            "client_id": client["client_id"], "redirect_uri": redirect, "response_type": "code",
            "scope": f"{EVENTS_SCOPE} {LIST_SCOPE}", "state": state,
            "code_challenge": challenge.decode(), "code_challenge_method": "S256",
            "access_type": "offline", "prompt": "consent"})
        threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.1}, daemon=True).start()
        try:
            wait_for_answer(server, url)
        finally:
            server.shutdown()
    if "error" in server.answer:
        raise Failure("error", "denied" if server.answer["error"] == ["access_denied"] else "api")
    return server.answer["code"][0], verifier, redirect


def wait_for_answer(server: Callback, url: str) -> None:
    try:
        # Arguments are visible to other users, so they can read `state` and
        # `code_challenge`. Neither is a secret, and without the verifier, which
        # stays here, our code cannot be traded, but they could spoil this sign-in.
        opener = subprocess.Popen(["xdg-open", url], stdin=subprocess.DEVNULL, start_new_session=True,
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        raise Failure("error", "browser") from None
    limit = time.monotonic() + LOGIN_LIMIT
    while not server.done.wait(0.2):
        # xdg-open: 3 is no program to open it with, 4 is that it failed.
        if opener.poll() in (3, 4):
            raise Failure("error", "browser")
        if time.monotonic() >= limit:
            raise Failure("error", "timeout")


# --- Commands --------------------------------------------------------------

UP_TO_DATE = {"state": "ok", "message": "Calendar is up to date."}


def setup(path: str) -> dict:
    try:
        with open(path, "rb") as download:
            data = json.loads(download.read(65536))
    except (OSError, ValueError):
        raise Failure("error", "badfile") from None
    if not isinstance(data, dict):
        raise Failure("error", "badfile")
    if "web" in data and "installed" not in data:
        raise Failure("error", "notdesktop")
    found = data.get("installed")
    client_id = found.get("client_id") if isinstance(found, dict) else None
    secret = found.get("client_secret", "") if isinstance(found, dict) else None
    if (not isinstance(client_id, str) or not isinstance(secret, str)
            or not re.fullmatch(r"[\w.-]+\.apps\.googleusercontent\.com", client_id, re.A)):
        raise Failure("error", "badfile")

    try:
        previous = read_secret("client")
    except Failure as failure:
        if failure.state != "locked":
            raise
        previous = None         # storing is what unlocks it
    # The addresses in the file are ignored: ours are constant.
    store_secret("client", {"client_id": client_id, "client_secret": secret})
    if not previous or previous.get("client_id") != client_id:
        with cache_lock():
            remove_cache()      # another project may mean another account
    return {"state": local_state(),
            "message": "Client saved in the keyring. You can delete the downloaded file."}


def login(ask: bool) -> dict:
    client = read_secret("client", ask)
    if not client or not isinstance(client.get("client_id"), str):
        raise Failure("unset")
    code, verifier, redirect = ask_browser(client)
    with cache_lock():
        google = Google()
        store_secret("token", google.exchange(client, code, verifier, redirect))
        google.restart_clock()  # the keyring may have waited for a password
        update(google)
    return UP_TO_DATE


def sync(ask: bool) -> dict:
    if ask:
        credentials(ask=True)   # may take as long as typing a password
    before = read_cache()
    with cache_lock() as waited:
        # Read with the lock held: `disconnect` may just have removed them.
        client, token = credentials()
        after = read_cache() if waited else None
        if after and (not before or after.get("syncedAt") != before.get("syncedAt")):
            return UP_TO_DATE   # the one waited for did the work
        google = Google()
        google.refresh(client, token)
        update(google)
    return UP_TO_DATE


def status() -> dict:
    return {"state": local_state()}


def disconnect(ask: bool, forget: bool) -> dict:
    if ask:
        read_secret("token", ask=True)
    token, failure = None, None
    with cache_lock():
        # Here first and at Google later: it has to work without network.
        try:
            try:
                token = read_secret("token")
                erase_secret("token")
                if forget:
                    erase_secret("client")
            finally:
                remove_cache()
        except Failure as problem:
            failure = problem   # reported once Google has been told
    revoked = True
    if token and isinstance(token.get("refresh_token"), str):
        revoked = Google().revoke(token["refresh_token"])
    if failure:
        raise failure
    if not revoked:
        return {"state": local_state(), "reason": "notrevoked"}
    return {"state": local_state(), "message": "Disconnected."}


def run(args: list) -> dict:
    command, rest = (args[0], args[1:]) if args else ("", [])
    flags = set(rest)
    if command == "setup" and len(rest) == 1:
        return setup(rest[0])
    if command == "login" and flags <= {"--ask"}:
        return login("--ask" in flags)
    if command == "sync" and flags <= {"--ask"}:
        return sync("--ask" in flags)
    if command == "status" and not rest:
        return status()
    if command == "disconnect" and flags <= {"--ask", "--forget"}:
        return disconnect("--ask" in flags, "--forget" in flags)
    raise Failure("error", "usage")


def main(args: list) -> int:
    code = 0
    try:
        result = run(args)
    except Failure as failure:
        result, code = {"state": failure.state, "reason": failure.reason}, 1
    except Exception:
        # A traceback could quote a token or somebody's calendar.
        result, code = {"state": "error", "reason": "internal"}, 1
    state, reason = result["state"], result.get("reason", "")
    cache = read_cache() or {}
    print(json.dumps({
        "state": state, "reason": reason,
        "message": result.get("message") or REASON_MESSAGES.get(reason) or STATE_MESSAGES[state],
        "syncedAt": cache.get("syncedAt"), "covers": cache.get("covers"),
        "calendars": cache.get("calendars") or []}), flush=True)
    return code


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except KeyboardInterrupt:
        sys.exit(130)
