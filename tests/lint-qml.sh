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

python3 -I - "$report" "$modules" <<'PY'
import json
import os
import re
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
# Some versions of qmllint (Qt 6.12.1) cannot read modules of Quickshell that
# are there and work: what uses them cannot be judged. One that is not there
# is still an error.
# qmllint says so once, in the first file that imports it.
files = report.get("files", [])
failed = {name for entry in files for warning in entry.get("warnings", [])
          for name in re.findall(r"Failed to import (Quickshell[.\w]*\w)", warning.get("message", ""))}
unreadable = [name for name in failed if os.path.isdir(os.path.join(sys.argv[2], *name.split(".")))]
unread = {}
for entry in files:
    path = entry.get("filename", "")
    name = path.rsplit("/", 1)[-1]
    with open(path, encoding="utf-8") as source:
        imports = re.findall(r"^import ([.\w]+)", source.read(), re.M)
    module = next((module for module in unreadable if module in imports), None)
    if module and not failed.intersection(imports).difference(unreadable):
        unread[name] = module
        continue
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
for name, module in sorted(unread.items()):
    print(f"QML lint: {name} not judged, this qmllint cannot read {module}")
print("QML lint: PASS")
PY
