#!/usr/bin/env -S python3 -I
"""Fetch synced lyrics for one track and print them.

Usage: lyrics.py ARTIST TITLE [ALBUM] [DURATION_SECONDS] [TRACK_URL]

When TRACK_URL is a Spotify track (spotify:track:ID or an open.spotify.com
link), Spotify's own lyrics are read first from spotifast's local cache
(${XDG_CACHE_HOME:-~/.cache}/spotifast/lyrics), so the island shows the same
synced lyrics as the Spotify client. Nothing is sent anywhere for that.
Otherwise, or when Spotify has no synced lyrics, LRCLIB is asked.

Output: the first line is SYNCED, PLAIN, INSTRUMENTAL or NONE; the lyrics
follow (LRC text for SYNCED). LRCLIB results, including misses, are cached
under ${XDG_CACHE_HOME:-~/.cache}/island-shell/lyrics so a track is looked up
once. Only artist, title, album and duration are sent to lrclib.net.
"""

import hashlib
import http.client
import time
import json
import os
import re
import signal
import sys
import urllib.error
import urllib.parse
import urllib.request

API = "https://lrclib.net/api"
USER_AGENT = "island-shell/1.0 (+https://lrclib.net)"
TIMEOUT = 6
MAX_BYTES = 1024 * 1024
MISS_TTL = 3 * 24 * 3600
# A *.tmp this old was left by a killed lookup; no write takes this long.
TMP_TTL = 10 * 60
# About 10 MB: years of songs, but not for ever.
MAX_ENTRIES = 2000
MAX_LYRICS_LINES = 5000
MAX_LYRICS_LINE = 1000

SPOTIFY_TRACK = re.compile(
    r"^(?:spotify:track:|https?://open\.spotify\.com/(?:intl-[a-z-]+/)?track/)"
    r"([A-Za-z0-9]{22})(?:[?#].*)?$")
# spotifast fetches a track's lyrics as it starts playing; give it this long.
SPOTIFAST_WAIT = 4.0
# spotifast drops Spotify's blank lines, so long instrumental breaks would
# keep the last sung line on screen. Clear a line after this many seconds
# when the next one is further away than SPOTIFY_GAP.
SPOTIFY_HOLD = 6.0
SPOTIFY_GAP = 10.0


def spotify_track_id(url: str) -> str:
    match = SPOTIFY_TRACK.match(url.strip())
    return match.group(1) if match else ""


def spotifast_running() -> bool:
    try:
        entries = os.listdir("/proc")
    except OSError:
        return False
    for entry in entries:
        if entry.isdigit():
            try:
                with open(f"/proc/{entry}/comm", encoding="utf-8") as comm:
                    if comm.read().strip() == "spotifast":
                        return True
            except OSError:
                continue
    return False


def lrc_stamp(milliseconds: float) -> str:
    centis = round(milliseconds / 10)
    return f"[{centis // 6000:02d}:{centis % 6000 / 100:05.2f}]"


def spotify_entry(found) -> tuple[str, str]:
    """Turn spotifast's cached Spotify lyrics into this script's output."""
    if not isinstance(found, dict):
        return "NONE", ""
    if found.get("instrumental"):
        return "INSTRUMENTAL", ""
    lines = []
    for line in found.get("lines") or []:
        if not isinstance(line, dict) or not isinstance(line.get("text"), str):
            continue
        text = " ".join(line["text"].split())
        at = line.get("at_ms")
        lines.append((at if isinstance(at, (int, float)) and at >= 0 else None, text))
    if not lines:
        return "NONE", ""
    if found.get("synced") is True and all(at is not None for at, _ in lines):
        lines.sort(key=lambda line: line[0])
        out = []
        for index, (at, text) in enumerate(lines):
            out.append(lrc_stamp(at) + " " + text)
            following = lines[index + 1][0] if index + 1 < len(lines) else None
            if text and (following is None or following - at > SPOTIFY_GAP * 1000):
                out.append(lrc_stamp(at + SPOTIFY_HOLD * 1000) + " ")
        return "SYNCED", "\n".join(out)
    return "PLAIN", "\n".join(text for _, text in lines)


def spotify_lyrics(track_id: str):
    """Spotify's lyrics for a track from spotifast's cache.

    Returns (kind, text), or None when spotifast has not looked the track up
    (or Spotify has no lyrics for it), so the caller falls back to LRCLIB.
    """
    if not track_id:
        return None
    base = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")
    path = os.path.join(base, "spotifast", "lyrics", f"spotify-v2-{track_id}.json")
    deadline = time.monotonic() + (SPOTIFAST_WAIT if spotifast_running() else 0)
    while True:
        try:
            with open(path, "rb") as cached:
                body = cached.read(MAX_BYTES + 1)
            if len(body) > MAX_BYTES:
                return None
            data = json.loads(body.decode("utf-8"))
            if not isinstance(data, dict):
                return None
            kind, text = spotify_entry(data.get("found"))
            return (kind, text) if kind != "NONE" else None
        except (OSError, ValueError):
            pass  # Not written yet, or caught mid-write.
        if time.monotonic() >= deadline:
            return None
        time.sleep(0.2)


def cache_path(key: str) -> str:
    base = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")
    directory = os.path.join(base, "island-shell", "lyrics")
    try:
        os.makedirs(directory, exist_ok=True)
        for private_dir in (os.path.dirname(directory), directory):
            if os.stat(private_dir).st_uid == os.getuid():
                os.chmod(private_dir, 0o700)
    except OSError:
        pass  # No cache: reading and writing the entry fail and are ignored.
    return os.path.join(directory, hashlib.sha1(key.encode("utf-8")).hexdigest() + ".txt")


def tidy_cache(directory: str) -> None:
    limit = time.time() - TMP_TTL
    try:
        names = os.listdir(directory)
    except OSError:
        return
    for name in names:
        if name.endswith(".tmp"):
            path = os.path.join(directory, name)
            try:
                if os.path.getmtime(path) < limit:
                    os.unlink(path)
            except OSError:
                pass  # Already gone, or not ours to remove.

    # One more than fits is about to be written: the oldest make room for it.
    entries = [os.path.join(directory, name) for name in names if name.endswith(".txt")]
    if len(entries) < MAX_ENTRIES:
        return
    try:
        entries.sort(key=os.path.getmtime)
        for path in entries[:len(entries) - MAX_ENTRIES + 1]:
            os.unlink(path)
    except OSError:
        pass  # Another lookup is tidying up too.


def fetch(endpoint: str, params: dict):
    url = f"{API}/{endpoint}?{urllib.parse.urlencode(params)}"
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
            body = response.read(MAX_BYTES + 1)
    except urllib.error.HTTPError as error:
        if error.code == 404:
            return None
        raise
    if len(body) > MAX_BYTES:
        return None
    return json.loads(body.decode("utf-8"))


def classify(entry) -> tuple[str, str]:
    if not isinstance(entry, dict):
        return "NONE", ""
    if entry.get("instrumental"):
        return "INSTRUMENTAL", ""
    synced = entry.get("syncedLyrics") or ""
    if synced.strip():
        return "SYNCED", synced
    plain = entry.get("plainLyrics") or ""
    if plain.strip():
        return "PLAIN", plain
    return "NONE", ""


NOISE_WORDS = (
    "official", "video", "music video", "lyric", "lyrics", "audio", "visualizer",
    "visualiser", "hd", "hq", "4k", "remaster", "remastered", "mono", "stereo",
    "explicit", "clean", "live", "mv", "m/v",
)
NOISE_GROUP = re.compile(r"\s*[(\[]([^()[\]]*)[)\]]")
FEATURING = re.compile(r"\s*[(\[]?\s*\b(?:feat|ft|featuring)\b\.?\s[^)\]]*[)\]]?\s*$", re.I)
DASH_SUFFIX = re.compile(r"\s+[-\u2013\u2014]\s+(?:[^-\u2013\u2014]*\b(?:remaster(?:ed)?|mono|stereo|"
                         r"official|lyrics?|audio|video|visuali[sz]er)\b[^-\u2013\u2014]*)$", re.I)
TOLERANCE = 5.0


def is_noise(text: str) -> bool:
    lowered = text.lower()
    if re.search(r"\b(?:feat|ft|featuring)\b", lowered):
        return True
    return any(re.search(r"(?<!\w)" + re.escape(word) + r"(?!\w)", lowered) for word in NOISE_WORDS)


def normalise(artist: str, title: str) -> tuple[str, str]:
    """Strip YouTube/streaming decoration from artist and title."""
    channel = bool(re.search(r"\s+-\s+Topic$|VEVO$", artist.strip(), re.I))
    artist = re.sub(r"\s+-\s+Topic$", "", artist.strip(), flags=re.I)
    artist = re.sub(r"\s*VEVO$", "", artist, flags=re.I).strip()
    title = title.strip()
    title = title.split("|")[0].strip() or title
    title = NOISE_GROUP.sub(lambda m: "" if is_noise(m.group(1)) else m.group(0), title)
    title = FEATURING.sub("", title)
    for _ in range(2):
        title = DASH_SUFFIX.sub("", title)
    title = re.sub(r"\s+", " ", title).strip(" -\u2013\u2014")

    # "Artist - Title" where the artist field is only a channel name.
    parts = re.split(r"\s+[-\u2013\u2014]\s+", title, maxsplit=1)
    if len(parts) == 2 and parts[0].strip() and parts[1].strip():
        head = parts[0].strip()
        squash = lambda text: re.sub(r"\W+", "", text).lower()
        # Only trust the split when the artist field looks like a channel;
        # otherwise "Song - Live Aid" would turn "Song" into an artist.
        if not artist or channel or squash(head) == squash(artist):
            artist, title = head, parts[1].strip()
    return artist.strip(), title.strip()


def duration_ok(entry: dict, duration: float) -> bool:
    if duration <= 0:
        return True
    value = entry.get("duration")
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return False
    return abs(value - duration) <= TOLERANCE


def pick(results, duration: float):
    """Best search result: synced first, then closest duration; never far off."""
    best, best_rank = ("NONE", ""), None
    for entry in results if isinstance(results, list) else []:
        if not isinstance(entry, dict) or not duration_ok(entry, duration):
            continue
        kind, text = classify(entry)
        if kind not in ("SYNCED", "PLAIN"):
            continue
        value = entry.get("duration")
        gap = abs(value - duration) if duration > 0 and isinstance(value, (int, float)) else 0
        rank = (kind != "SYNCED", gap)
        if best_rank is None or rank < best_rank:
            best, best_rank = (kind, text), rank
    return best


def lookup(artist: str, title: str, album: str, duration: float) -> tuple[str, str]:
    attempts = [(artist, title, album)]
    normalised = normalise(artist, title)
    # Without a duration nothing confirms a fuzzy match: only the exact
    # lookup on the original metadata may be used.
    if duration > 0 and normalised != (artist, title) and normalised[1]:
        attempts.append((normalised[0], normalised[1], ""))
    # MPRIS joins several artists with ", " ("A, B"); LRCLIB lists the main
    # one only. The duration check keeps this from matching another song.
    first = artist.split(", ")[0].strip()
    if duration > 0 and first and first != artist:
        for _, track, _ in list(attempts):
            if (first, track, "") not in attempts:
                attempts.append((first, track, ""))

    best = ("NONE", "")
    for name, track, disc in attempts:
        params = {"artist_name": name, "track_name": track}
        if disc:
            params["album_name"] = disc
        if duration > 0:
            params["duration"] = str(round(duration))
        entry = fetch("get", params)
        if isinstance(entry, dict) and not duration_ok(entry, duration):
            entry = None
        kind, text = classify(entry)
        if kind in ("SYNCED", "INSTRUMENTAL"):
            return kind, text
        if best[0] == "NONE":
            best = (kind, text)

        if duration <= 0:
            break
        # Fall back to a search; prefer synced results whose length matches.
        candidate = pick(fetch("search", {"artist_name": name, "track_name": track}), duration)
        if candidate[0] == "SYNCED":
            return candidate
        if best[0] == "NONE":
            best = candidate
    return best


def main() -> int:
    signal.alarm(60)
    if len(sys.argv) < 3:
        print("NONE")
        return 0
    artist, title = clean_query(sys.argv[1]), clean_query(sys.argv[2])
    album = sys.argv[3].strip() if len(sys.argv) > 3 else ""
    try:
        duration = float(sys.argv[4]) if len(sys.argv) > 4 else 0.0
    except ValueError:
        duration = 0.0
    if not title:
        print("NONE")
        return 0

    spotify = spotify_lyrics(spotify_track_id(sys.argv[5]) if len(sys.argv) > 5 else "")
    if spotify and spotify[0] in ("SYNCED", "INSTRUMENTAL"):
        sys.stdout.write(spotify[0] + "\n" + spotify[1])
        return 0
    # Spotify only has plain lyrics (or none): LRCLIB may have them synced.
    content = lrclib(artist, title, album, duration)
    if spotify and not content.startswith("SYNCED"):
        content = spotify[0] + "\n" + spotify[1]
    sys.stdout.write(content)
    return 0


def clean_query(value: str) -> str:
    return re.sub(r"\s+", " ", value).strip()[:300]


def limit_lyrics(text: str) -> str:
    lines = text.splitlines()[:MAX_LYRICS_LINES]
    return "\n".join(line[:MAX_LYRICS_LINE] for line in lines)


def lrclib(artist: str, title: str, album: str, duration: float) -> str:
    path = cache_path("\x1f".join((artist.lower(), title.lower(), str(round(duration)))))
    try:
        with open(path, encoding="utf-8") as cached:
            content = cached.read()
        if content and (not content.startswith("NONE") or time.time() - os.path.getmtime(path) < MISS_TTL):
            return content
    except (OSError, UnicodeError):
        pass

    try:
        kind, text = lookup(artist, title, album, duration)
    except (OSError, ValueError, urllib.error.URLError, http.client.HTTPException):
        return "NONE\n"  # Network failure: do not cache, try again next time.

    content = kind + "\n" + limit_lyrics(text)
    # Write then rename, so a lookup killed mid-write (the island stops
    # stale lookups when the track changes) never leaves a truncated entry.
    tidy_cache(os.path.dirname(path))
    partial = f"{path}.{os.getpid()}.tmp"
    try:
        with open(partial, "w", encoding="utf-8") as cached:
            cached.write(content)
        os.replace(partial, path)
    except OSError:
        try:
            os.unlink(partial)
        except OSError:
            pass
    return content


if __name__ == "__main__":
    sys.exit(main())
