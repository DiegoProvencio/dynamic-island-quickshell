#!/usr/bin/env bash
# Reads a player's MPRIS Position several times in a row, for about 1.3 s, and
# prints "<wall clock, µs> <position, µs>" each time. It only reads.
# Usage: player-position.sh BUS_NAME
set -u

[[ "${1:-}" == org.mpris.MediaPlayer2.* ]] || exit 2
for _ in {1..12}; do
    reading=$(busctl --user --timeout=1 get-property "$1" /org/mpris/MediaPlayer2 \
        org.mpris.MediaPlayer2.Player Position 2>/dev/null) || exit 1
    printf '%s %s\n' "${EPOCHREALTIME/[.,]/}" "${reading#x }"
    sleep 0.1
done
