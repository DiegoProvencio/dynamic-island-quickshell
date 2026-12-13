#!/usr/bin/env bash
# Offline checks for gcal.py: see test-gcal.py. Never touches Google, the
# user's keyring or the browser.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
exec python3 -I "$root/tests/test-gcal.py" "$@"
