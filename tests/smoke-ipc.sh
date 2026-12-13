#!/usr/bin/env bash
# Manual smoke test: drives the running island through its demo IPC calls and
# says what should be on screen at each step. Not part of `make test`.
# Usage: tests/smoke-ipc.sh [--yes]
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

case "${1:-}" in
    --yes) ;;
    "")
        printf 'This drives the island on your desktop for about 35 s. Continue? [y/N] '
        read -r answer || answer=
        [[ "$answer" == [yY] ]] || { printf 'Cancelled.\n'; exit 1; }
        ;;
    *)
        printf 'Usage: %s [--yes]\n' "$0" >&2
        exit 2
        ;;
esac

# step "what should be visible" function [arguments…]
step() {
    local expected=$1
    shift
    printf '%-24s %s\n' "$*" "$expected"
    qs -n -p "$root" ipc call island "$@"
    sleep 2
}

step 'Earbud connection card with name and battery' previewConnect
step 'The card expands into the device details' expandFully
step 'Folds back to a compact view' collapse
step 'Control centre panel' controlCenter
step 'Calendar panel' calendar
step 'Workspace overview' overview
step 'Lyrics panel (without media, nothing changes)' lyrics
step 'The panel folds (needed to see the views below)' collapse
step 'Clock pill' view clock
step 'Earbuds pill, if earbuds are known (else automatic view)' view device
step 'Workspace pill, in bar mode only (else automatic view)' view workspaces
step 'Back to the automatic view ("")' view ''
step 'Notice "Prueba / Smoke"' notice Prueba Smoke
step 'One-minute timer starts in its independent pill (seen once the notice ends)' startTimer 1
step 'Legacy timer view request is accepted without changing the view' view timer
step 'Timer goes away' cancelTimer
step 'Katana cut of the earbuds' previewDisconnect
step 'Island hides (bar mode: rests as the workspace pill)' hide
printf 'Done.\n'
