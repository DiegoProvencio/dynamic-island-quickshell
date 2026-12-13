#!/usr/bin/env bash
# Runs the QtTest suites in tests/qml with Qt 6's qmltestrunner.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
if ! runner=$("$root/tests/qt-tool.sh" qmltestrunner); then
    printf 'QML tests: SKIP (Qt 6 qmltestrunner not found)\n'
    exit 0
fi

cd -- "$root"
# Quickshell's own types only exist inside it: the controllers get stand-ins.
QT_QPA_PLATFORM=offscreen "$runner" -import tests/qml/mocks -input tests/qml
