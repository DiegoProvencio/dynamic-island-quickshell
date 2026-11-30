#!/usr/bin/env -S python3 -I
"""Fetch synced lyrics for one track from LRCLIB and print them.

Usage: lyrics.py ARTIST TITLE [ALBUM] [DURATION_SECONDS]

Output: the first line is SYNCED, PLAIN, INSTRUMENTAL or NONE; the lyrics
follow (LRC text for SYNCED). Results, including misses, are cached under
${XDG_CACHE_HOME:-~/.cache}/island-shell/lyrics so a track is looked up once.
Only artist, title, album and duration are sent to lrclib.net.
"""

import hashlib
import time
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

API = "https://lrclib.net/api"
USER_AGENT = "island-shell/1.0 (+https://lrclib.net)"
TIMEOUT = 6
MAX_BYTES = 1024 * 1024
MISS_TTL = 3 * 24 * 3600


def cache_path(key: str) -> str:
    base = os.environ.get("XDG_CACHE_HOME") or os.path.join(os.path.expanduser("~"), ".cache")
    directory = os.path.join(base, "island-shell", "lyrics")
    os.makedirs(directory, exist_ok=True)
    return os.path.join(directory, hashlib.sha1(key.encode("utf-8")).hexdigest() + ".txt")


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


def lookup(artist: str, title: str, album: str, duration: float) -> tuple[str, str]:
    params = {"artist_name": artist, "track_name": title}
    if album:
        params["album_name"] = album
    if duration > 0:
        params["duration"] = str(round(duration))
    kind, text = classify(fetch("get", params))
    if kind in ("SYNCED", "INSTRUMENTAL"):
        return kind, text

    # Fall back to a search; prefer synced results whose length matches.
    results = fetch("search", {"artist_name": artist, "track_name": title}) or []
    best = (kind, text)
    for entry in results if isinstance(results, list) else []:
        if duration > 0 and isinstance(entry.get("duration"), (int, float)):
            if abs(entry["duration"] - duration) > max(4, duration * 0.08):
                continue
        candidate = classify(entry)
        if candidate[0] == "SYNCED":
            return candidate
        if best[0] == "NONE" and candidate[0] != "NONE":
            best = candidate
    return best


def main() -> int:
    if len(sys.argv) < 3:
        print("NONE")
        return 0
    artist, title = sys.argv[1].strip(), sys.argv[2].strip()
    album = sys.argv[3].strip() if len(sys.argv) > 3 else ""
    try:
        duration = float(sys.argv[4]) if len(sys.argv) > 4 else 0.0
    except ValueError:
        duration = 0.0
    if not title:
        print("NONE")
        return 0

    path = cache_path("\x1f".join((artist.lower(), title.lower(), str(round(duration)))))
    try:
        with open(path, encoding="utf-8") as cached:
            content = cached.read()
        if not content.startswith("NONE") or time.time() - os.path.getmtime(path) < MISS_TTL:
            sys.stdout.write(content)
            return 0
    except OSError:
        pass

    try:
        kind, text = lookup(artist, title, album, duration)
    except (OSError, ValueError, urllib.error.URLError):
        print("NONE")  # Network failure: do not cache, try again next time.
        return 0

    content = kind + "\n" + text
    try:
        with open(path, "w", encoding="utf-8") as cached:
            cached.write(content)
    except OSError:
        pass
    sys.stdout.write(content)
    return 0


if __name__ == "__main__":
    sys.exit(main())
