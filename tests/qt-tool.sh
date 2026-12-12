#!/usr/bin/env bash
# Prints the path of a Qt 6 tool (qmllint, qmltestrunner, qsb), or with "qml"
# the folder of Qt's QML modules, wherever the distribution keeps them.
# Usage: tests/qt-tool.sh NAME|qml
set -u

name=${1:?usage: qt-tool.sh NAME|qml}

query() {
    local tool
    for tool in qtpaths6 qtpaths-qt6 qmake6 qmake-qt6; do
        command -v "$tool" >/dev/null 2>&1 || continue
        "$tool" -query "$1" 2>/dev/null && return
    done
    return 1
}

if [[ $name == qml ]]; then
    IFS=: read -ra folders <<< "${QML_IMPORT_PATH:-}:${QML2_IMPORT_PATH:-}:${NIXPKGS_QT6_QML_IMPORT_PATH:-}:$(query QT_INSTALL_QML)"
    for folder in "${folders[@]}" /usr/lib/qt6/qml /usr/lib64/qt6/qml /usr/lib/*/qt6/qml; do
        [[ -d $folder/QtQuick ]] || continue
        printf '%s\n' "$folder"
        exit 0
    done
    exit 1
fi

for candidate in "$(query QT_INSTALL_BINS)/$name" "$(query QT_INSTALL_LIBEXECS)/$name" \
    "/usr/lib/qt6/bin/$name" "/usr/lib64/qt6/bin/$name" "${name}6" "$name-qt6" "$name"; do
    path=$(command -v "$candidate" 2>/dev/null) || continue
    # Without a 6 in its path it may be Qt 5's.
    if [[ $name != qsb && $path != *6* ]]; then
        "$path" --version 2>/dev/null | grep -q ' 6' || continue
    fi
    printf '%s\n' "$path"
    exit 0
done
exit 1
