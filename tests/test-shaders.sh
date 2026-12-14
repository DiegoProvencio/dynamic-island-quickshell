#!/usr/bin/env bash
# The island loads the compiled shaders (*.qsb), so an edit without
# `make shaders` would go unnoticed: that target also notes which sources it
# compiled, and they must still be the same.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd -- "$root/assets/shaders"
for source in *.frag *.vert; do
    [[ -s "$source.qsb" ]] || { printf 'Missing %s.qsb: run make shaders\n' "$source" >&2; exit 1; }
    grep -qF -- "  $source" sources.sha256 || { printf '%s was never compiled: run make shaders\n' "$source" >&2; exit 1; }
done
sha256sum --quiet --check sources.sha256 >&2 || { printf 'A shader changed: run make shaders\n' >&2; exit 1; }
grep -qF "\"$(sha256sum sources.sha256 | cut -c1-8)\"" ../../qml/shaders.js || { printf 'qml/shaders.js is of other shaders: run make shaders\n' >&2; exit 1; }
printf 'Shader tests: PASS\n'
