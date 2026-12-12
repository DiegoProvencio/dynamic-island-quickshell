#!/usr/bin/env bash
# player-position.sh against a mocked busctl.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
mock=$(mktemp -d)
trap 'rm -rf "$mock"' EXIT

printf '#!/bin/sh\necho "x 83054000"\n' > "$mock/busctl"
chmod +x "$mock/busctl"
out=$(PATH="$mock:$PATH" "$root/scripts/player-position.sh" org.mpris.MediaPlayer2.test)
[[ $(wc -l <<<"$out") == 12 ]]
[[ $(grep -cE '^[0-9]{16} 83054000$' <<<"$out") == 12 ]]

printf '#!/bin/sh\nexit 1\n' > "$mock/busctl"
if PATH="$mock:$PATH" "$root/scripts/player-position.sh" org.mpris.MediaPlayer2.test; then exit 1; fi
if "$root/scripts/player-position.sh" org.example.Other; then exit 1; fi
printf 'Player position tests: PASS\n'
