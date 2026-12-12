#!/usr/bin/env bash
# Runs the QtTest suites in tests/qml with Qt 6's qmltestrunner.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
if ! runner=$("$root/tests/qt-tool.sh" qmltestrunner); then
    printf 'QML tests: SKIP (Qt 6 qmltestrunner not found)\n'
    exit 0
fi

cd -- "$root"
QT_QPA_PLATFORM=offscreen "$runner" -input tests/qml
