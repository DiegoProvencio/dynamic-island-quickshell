#!/usr/bin/env bash
# Offline checks for lyrics.py: cached results are served without network
# access, an empty title returns NONE, and normalisation plus the search
# fallback are exercised against a mocked fetch().
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT

key=$(printf 'artist\x1ftitle\x1f200' | sha1sum | cut -d' ' -f1)
mkdir -p "$cache/island-shell/lyrics"
printf 'SYNCED\n[00:01.00] hola\n' > "$cache/island-shell/lyrics/$key.txt"

output=$(XDG_CACHE_HOME="$cache" python3 -I "$root/scripts/lyrics.py" "Artist" "Title" "" 200)
[[ $output == $'SYNCED\n[00:01.00] hola' ]] || { echo "cache read failed: $output"; exit 1; }

output=$(XDG_CACHE_HOME="$cache" python3 -I "$root/scripts/lyrics.py" "Artist" "" "" 200)
[[ $output == "NONE" ]] || { echo "empty title should return NONE: $output"; exit 1; }

LYRICS_ROOT="$root/scripts" python3 -I - <<'PY' || exit 1
import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.environ["LYRICS_ROOT"])
import lyrics

def check(label, got, want):
    if got != want:
        print(f"{label}: got {got!r}, want {want!r}")
        sys.exit(1)

norm = {
    ("Artist - Topic", "Song (Official Video)"): ("Artist", "Song"),
    ("Chan", "Song [Official Music Video]"): ("Chan", "Song"),
    ("Artist", "Song (Lyrics)"): ("Artist", "Song"),
    ("Artist", "Song (Audio)"): ("Artist", "Song"),
    ("Artist", "Song (Remastered 2011)"): ("Artist", "Song"),
    ("Artist", "Song - Remastered"): ("Artist", "Song"),
    ("Artist", "Song - 2011 Remaster"): ("Artist", "Song"),
    ("Artist", "Song (feat. Other)"): ("Artist", "Song"),
    ("Artist", "Song ft. Other"): ("Artist", "Song"),
    ("Artist", "Song | Some Channel"): ("Artist", "Song"),
    ("SomeChannel", "Band - Song (Official Video)"): ("SomeChannel", "Band - Song"),
    ("RickAstleyVEVO", "Rick Astley - Never Gonna Give You Up"): ("Rick Astley", "Never Gonna Give You Up"),
    ("Some - Topic", "Band - Song"): ("Band", "Song"),
    ("", "Band - Song"): ("Band", "Song"),
    ("Queen", "Bohemian Rhapsody - Live Aid"): ("Queen", "Bohemian Rhapsody - Live Aid"),
    ("The Beatles", "Hey Jude - Take 1"): ("The Beatles", "Hey Jude - Take 1"),
    ("Band", "Song - Acoustic"): ("Band", "Song - Acoustic"),
    ("Band", "Band - Song"): ("Band", "Song"),
    ("Artist", "Song (Piano Version)"): ("Artist", "Song (Piano Version)"),
    ("Artist", "Plain Title"): ("Artist", "Plain Title"),
}
for args, want in norm.items():
    check(f"normalise{args}", lyrics.normalise(*args), want)

check("bounded whitespace query", len(lyrics.clean_query("  a   " * 1000)), 300)
check("long whitespace normalise", lyrics.normalise("Artist", " " * 4000), ("Artist", ""))
check("long open bracket normalise", lyrics.normalise("Artist", "[" * 4000), ("Artist", "[" * 4000))
check("lyrics limits", lyrics.limit_lyrics("x" * 1001 + "\n" + "y\n" * 5000).count("\n"), 4999)

synced = lambda d, t="[00:01.00] x": {"duration": d, "syncedLyrics": t, "plainLyrics": "x"}
plain = lambda d: {"duration": d, "syncedLyrics": None, "plainLyrics": "x"}

# Search picks the synced result with the closest duration.
results = [plain(200), synced(206), synced(201, "[00:02.00] best"), synced(400)]
check("pick", lyrics.pick(results, 200), ("SYNCED", "[00:02.00] best"))
check("pick plain only", lyrics.pick([plain(199)], 200), ("PLAIN", "x"))
# Far-off durations are rejected.
check("pick far", lyrics.pick([synced(260), plain(150)], 200), ("NONE", ""))
check("pick unknown duration", lyrics.pick([synced(260)], 0), ("SYNCED", "[00:01.00] x"))

# Full lookup: exact get misses, search finds it; second attempt uses the
# normalised name; only artist/title/duration are sent.
calls = []
def fake(endpoint, params):
    calls.append((endpoint, dict(params)))
    if endpoint == "search" and params["track_name"] == "Song":
        return [synced(300, "[00:09.00] far"), synced(201, "[00:03.00] ok")]
    return None
lyrics.fetch = fake
check("lookup", lyrics.lookup("Artist - Topic", "Song (Official Video)", "", 200), ("SYNCED", "[00:03.00] ok"))
check("attempt order", [c[0] for c in calls], ["get", "search", "get", "search"])
check("original first", calls[0][1]["track_name"], "Song (Official Video)")
for _, params in calls:
    check("params", set(params) <= {"artist_name", "track_name", "duration"}, True)

# No duration: only the exact get on the original metadata is used.
calls.clear()
check("no duration", lyrics.lookup("A - Topic", "B (Official Video)", "", 0), ("NONE", ""))
check("no duration calls", [(c[0], c[1]["track_name"]) for c in calls], [("get", "B (Official Video)")])

lyrics.fetch = lambda endpoint, params: [synced(300)] if endpoint == "search" else None
check("far lookup", lyrics.lookup("A", "B", "", 200), ("NONE", ""))

# Several artists joined by MPRIS ("A, B"): the main one is tried too.
lyrics.fetch = lambda endpoint, params: synced(200, "[00:04.00] main") if endpoint == "get" and params["artist_name"] == "Main" else None
check("first artist", lyrics.lookup("Main, Guest", "Song", "", 200), ("SYNCED", "[00:04.00] main"))
PY

# Spotify's own lyrics, read from spotifast's cache, win over LRCLIB when
# synced; only well-formed Spotify track ids are looked up.
spot="$cache/spotifast/lyrics"
mkdir -p "$spot"
sid=AAAAAAAAAAAAAAAAAAAAA1
printf '%s' '{"found":{"lines":[{"at_ms":1000,"text":"uno"},{"at_ms":3500,"text":" dos "},{"at_ms":20000,"text":"tres"}],"synced":true,"instrumental":false}}' > "$spot/spotify-v2-$sid.json"
output=$(XDG_CACHE_HOME="$cache" python3 -I "$root/scripts/lyrics.py" "Artist" "Title" "" 200 "https://open.spotify.com/track/$sid?si=x")
want=$'SYNCED\n[00:01.00] uno\n[00:03.50] dos\n[00:09.50] \n[00:20.00] tres\n[00:26.00] '
[[ $output == "$want" ]] || { echo "spotify synced: $output"; exit 1; }

# Spotify has no lyrics: LRCLIB (here its cache) answers.
printf '{"found":null}' > "$spot/spotify-v2-$sid.json"
output=$(XDG_CACHE_HOME="$cache" python3 -I "$root/scripts/lyrics.py" "Artist" "Title" "" 200 "spotify:track:$sid")
[[ $output == $'SYNCED\n[00:01.00] hola' ]] || { echo "spotify miss should fall back: $output"; exit 1; }

# Spotify only has plain lyrics: synced LRCLIB lyrics win, else Spotify's.
printf '%s' '{"found":{"lines":[{"at_ms":null,"text":"a"},{"at_ms":null,"text":"b"}],"synced":false,"instrumental":false}}' > "$spot/spotify-v2-$sid.json"
output=$(XDG_CACHE_HOME="$cache" python3 -I "$root/scripts/lyrics.py" "Artist" "Title" "" 200 "spotify:track:$sid")
[[ $output == $'SYNCED\n[00:01.00] hola' ]] || { echo "synced LRCLIB should beat plain Spotify: $output"; exit 1; }
key2=$(printf 'other\x1fsong\x1f200' | sha1sum | cut -d' ' -f1)
printf 'NONE\n' > "$cache/island-shell/lyrics/$key2.txt"
output=$(XDG_CACHE_HOME="$cache" python3 -I "$root/scripts/lyrics.py" "Other" "Song" "" 200 "spotify:track:$sid")
[[ $output == $'PLAIN\na\nb' ]] || { echo "plain Spotify lyrics expected: $output"; exit 1; }

# A malformed id (path traversal) is ignored.
cp "$spot/spotify-v2-$sid.json" "$cache/spotify-v2-x.json"
output=$(XDG_CACHE_HOME="$cache" python3 -I "$root/scripts/lyrics.py" "Artist" "Title" "" 200 "spotify:track:../../spotify-v2-x")
[[ $output == $'SYNCED\n[00:01.00] hola' ]] || { echo "bad id should be ignored: $output"; exit 1; }

XDG_CACHE_HOME="$cache" LYRICS_ROOT="$root/scripts" python3 -I - <<'PY' || exit 1
import os, sys, threading, time
sys.dont_write_bytecode = True
sys.path.insert(0, os.environ["LYRICS_ROOT"])
import lyrics

def check(label, got, want):
    if got != want:
        print(f"{label}: got {got!r}, want {want!r}")
        sys.exit(1)

spot = os.path.join(os.environ["XDG_CACHE_HOME"], "spotifast", "lyrics")
check("stamp rounding", lyrics.lrc_stamp(59996), "[01:00.00]")
check("instrumental", lyrics.spotify_entry({"lines": [], "synced": True, "instrumental": True}), ("INSTRUMENTAL", ""))
check("synced without times", lyrics.spotify_entry({"lines": [{"at_ms": 5, "text": "a"}, {"text": "b"}], "synced": True})[0], "PLAIN")

# spotifast not running: a missing file is not waited for.
lyrics.spotifast_running = lambda: False
start = time.monotonic()
check("missing, no wait", lyrics.spotify_lyrics("BBBBBBBBBBBBBBBBBBBBB2"), None)
check("no wait time", time.monotonic() - start < 0.5, True)
with open(os.path.join(spot, "spotify-v2-CCCCCCCCCCCCCCCCCCCCC3.json"), "w") as broken:
    broken.write("{")
check("corrupt file", lyrics.spotify_lyrics("CCCCCCCCCCCCCCCCCCCCC3"), None)

# spotifast running: the file written a moment later is picked up.
lyrics.spotifast_running = lambda: True
lyrics.SPOTIFAST_WAIT = 2.0
def write_later():
    time.sleep(0.3)
    with open(os.path.join(spot, "spotify-v2-DDDDDDDDDDDDDDDDDDDDD4.json"), "w") as late:
        late.write('{"found":{"lines":[{"at_ms":2000,"text":"late"},{"at_ms":4000,"text":"line"}],"synced":true}}')
threading.Thread(target=write_later).start()
start = time.monotonic()
check("waits for spotifast", lyrics.spotify_lyrics("DDDDDDDDDDDDDDDDDDDDD4"), ("SYNCED", "[00:02.00] late\n[00:04.00] line\n[00:10.00] "))
check("wait time", time.monotonic() - start < 1.5, True)
PY

# Failures around LRCLIB and the cache, with the network simulated.
XDG_CACHE_HOME="$cache/failures" LYRICS_ROOT="$root/scripts" python3 -I - <<'PY' || exit 1
import http.client, io, json, os, sys, time, urllib.error, urllib.request
sys.dont_write_bytecode = True
sys.path.insert(0, os.environ["LYRICS_ROOT"])
import lyrics

failed = []
def check(label, got, want):
    if got != want:
        print(f"{label}: got {got!r}, want {want!r}")
        failed.append(label)

def run(title):
    try:
        return lyrics.lrclib("Artist", title, "", 200)
    except Exception as error:
        return f"raised {type(error).__name__}"

def raising(error):
    def fail(*args, **kwargs):
        raise error
    return fail

def no_network(*args, **kwargs):
    raise AssertionError("test tried to reach the network")
urllib.request.urlopen = no_network

directory = os.path.join(os.environ["XDG_CACHE_HOME"], "island-shell", "lyrics")
entries = lambda: sorted(os.listdir(directory))
real_fetch = lyrics.fetch
hit = {"duration": 200, "syncedLyrics": "[00:01.00] x"}

lyrics.fetch = raising(urllib.error.URLError("offline"))
check("network failure", run("offline"), "NONE\n")
check("private cache directory", os.stat(directory).st_mode & 0o777, 0o700)
check("private cache parent", os.stat(os.path.dirname(directory)).st_mode & 0o777, 0o700)
check("network failure not cached", entries(), [])

# A cached miss is trusted for MISS_TTL, then asked again.
lyrics.fetch = lambda endpoint, params: None
check("miss", run("old miss"), "NONE\n")
lyrics.fetch = lambda endpoint, params: hit
check("fresh miss served from cache", run("old miss"), "NONE\n")
old = time.time() - lyrics.MISS_TTL - 60
os.utime(os.path.join(directory, entries()[0]), (old, old))
check("expired miss asked again", run("old miss"), "SYNCED\n[00:01.00] x")

# Empty and invalid UTF-8 cache entries are retried instead of treated as hits.
for title, raw in (("empty cache", b""), ("invalid cache", b"\xff")):
    cache_path = lyrics.cache_path("\x1f".join(("artist", title, "200")))
    with open(cache_path, "wb") as broken:
        broken.write(raw)
    lyrics.fetch = lambda endpoint, params: hit
    check(title, run(title), "SYNCED\n[00:01.00] x")

# An oversized response is discarded even when it is valid JSON.
lyrics.fetch = real_fetch
body = json.dumps(hit).encode() + b" " * lyrics.MAX_BYTES
urllib.request.urlopen = lambda *args, **kwargs: io.BytesIO(body)
check("oversized response", run("huge"), "NONE\n")

before = entries()
for error in (http.client.IncompleteRead(b""), http.client.BadStatusLine("x")):
    urllib.request.urlopen = raising(error)
    check(type(error).__name__, run("broken"), "NONE\n")
check("HTTP errors not cached", entries(), before)
urllib.request.urlopen = no_network

# Writing an entry removes orphaned partial files, but not recent ones.
for name, age in (("orphan.txt.1.tmp", 11 * 60), ("recent.txt.2.tmp", 9 * 60), ("kept.txt", 11 * 60)):
    path = os.path.join(directory, name)
    open(path, "w").close()
    os.utime(path, (time.time() - age, time.time() - age))
lyrics.fetch = lambda endpoint, params: hit
run("cleanup")
check("stale partials", [n for n in entries() if n.startswith(("orphan", "recent", "kept"))],
      ["kept.txt", "recent.txt.2.tmp"])

# A full cache drops its oldest entries.
lyrics.MAX_ENTRIES = len([n for n in entries() if n.endswith(".txt")])
os.utime(os.path.join(directory, "kept.txt"), (1, 1))
run("one more")
check("full cache", ("kept.txt" in entries(), len([n for n in entries() if n.endswith(".txt")])),
      (False, lyrics.MAX_ENTRIES))
lyrics.MAX_ENTRIES = 2000

# A cache directory that cannot be created (here: below a file) is skipped.
blocker = os.path.join(os.environ["XDG_CACHE_HOME"], "blocker")
open(blocker, "w").close()
os.environ["XDG_CACHE_HOME"] = blocker
check("unusable cache", run("uncached"), "SYNCED\n[00:01.00] x")

sys.exit(1 if failed else 0)
PY

echo "Lyrics cache tests: PASS"
