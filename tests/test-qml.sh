#!/usr/bin/env bash
# Runs the QtTest suites in tests/qml with Qt 6's qmltestrunner.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
runner=/usr/lib/qt6/bin/qmltestrunner
if [[ ! -x "$runner" ]]; then
    printf 'QML tests: SKIP (%s not found)\n' "$runner"
    exit 0
fi

cd -- "$root"
QT_QPA_PLATFORM=offscreen "$runner" -input tests/qml
