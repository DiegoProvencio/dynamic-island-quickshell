#!/usr/bin/env bash
set -u -o pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# Exit status 3 means the palette comes from the theme colour because the
# cover could not be read (none, or the download failed): fine to show, but
# not to cache under the cover's URL.
source_color=$(ALBUM_COLOR_FALLBACK_STATUS=3 "$script_dir/album-color.sh" "${1:-}")
color_status=$?
[[ "$source_color" =~ ^#[0-9a-fA-F]{6}$ ]] || { source_color="#756b88"; color_status=3; }

# --dry-run is essential here: the user's Matugen config has global wallpaper,
# template and reload hooks. This process only asks Matugen for a palette.
matugen color hex "$source_color" \
    --config "${HOME}/.config/matugen/config.toml" \
    --type scheme-tonal-spot --mode dark --dry-run --json hex || exit
(( color_status == 0 )) || exit 3
