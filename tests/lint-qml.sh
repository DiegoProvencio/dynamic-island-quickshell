#!/usr/bin/env bash
# Lints every QML file with Qt 6's qmllint and fails on any warning that is
# not a known false positive of Quickshell's type information (listed below).
# Set QMLLINT to use another one than the one found (see qt-tool.sh).
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
qmllint=${QMLLINT:-$("$root/tests/qt-tool.sh" qmllint)} || qmllint=
modules=$("$root/tests/qt-tool.sh" qml) || modules=/usr/lib/qt6/qml
if [[ -z "$qmllint" ]]; then
    printf 'QML lint: SKIP (Qt 6 qmllint not found; set QMLLINT)\n'
    exit 0
fi

report=$(mktemp)
trap 'rm -f -- "$report"' EXIT
cd -- "$root"
"$qmllint" -I "$modules" --json "$report" shell.qml qml/*.qml >/dev/null 2>&1 || true

python3 -I - "$report" <<'PY'
import json
import sys

# Quickshell's qmltypes do not describe these members, so qmllint reports
# them although they exist at run time.
KNOWN = (
    'Member "values" not found on type "UntypedObjectModel"',
    'Member "name" not found on type "QuickshellScreenInfo"',
    'Type "BluetoothAdapter" of property "defaultAdapter" not found',
    'Type PanelWindow is not creatable',
)

with open(sys.argv[1], encoding="utf-8") as handle:
    report = json.load(handle)
problems = []
for entry in report.get("files", []):
    name = entry.get("filename", "").rsplit("/", 1)[-1]
    for warning in entry.get("warnings", []):
        if warning.get("type") not in ("warning", "critical"):
            continue
        message = warning.get("message", "")
        if any(known in message for known in KNOWN):
            continue
        problems.append(f"{name}:{warning.get('line')}:{warning.get('column')}: "
                        f"[{warning.get('id')}] {message}")
for problem in problems:
    print(problem)
if problems:
    print(f"QML lint: {len(problems)} warning(s)")
    sys.exit(1)
print("QML lint: PASS")
PY
