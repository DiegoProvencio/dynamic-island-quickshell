#!/usr/bin/env bash
set -u -o pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
source_color=$("$script_dir/album-color.sh" "${1:-}")
[[ "$source_color" =~ ^#[0-9a-fA-F]{6}$ ]] || source_color="#756b88"

# --dry-run is essential here: the user's Matugen config has global wallpaper,
# template and reload hooks. This process only asks Matugen for a palette.
exec matugen color hex "$source_color" \
    --config "${HOME}/.config/matugen/config.toml" \
    --type scheme-tonal-spot --mode dark --dry-run --json hex
