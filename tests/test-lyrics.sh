#!/usr/bin/env bash
# Offline checks for lyrics.py: cached results are served without network
# access, and an empty title returns NONE.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT

key=$(printf 'artist\x1ftitle\x1f200' | sha1sum | cut -d' ' -f1)
mkdir -p "$cache/island-shell/lyrics"
printf 'SYNCED\n[00:01.00] hola\n' > "$cache/island-shell/lyrics/$key.txt"

output=$(XDG_CACHE_HOME="$cache" python3 -I "$root/lyrics.py" "Artist" "Title" "" 200)
[[ $output == $'SYNCED\n[00:01.00] hola' ]] || { echo "cache read failed: $output"; exit 1; }

output=$(XDG_CACHE_HOME="$cache" python3 -I "$root/lyrics.py" "Artist" "" "" 200)
[[ $output == "NONE" ]] || { echo "empty title should return NONE: $output"; exit 1; }

echo "Lyrics cache tests: PASS"
