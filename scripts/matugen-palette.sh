#!/usr/bin/env bash
# The palette of a cover, as the JSON Matugen prints. Usage: matugen-palette.sh [--public] URL
# Without Matugen it is worked out here, in the same form and simpler.
set -u -o pipefail

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# Exit status 3 means the palette comes from the theme colour because the
# cover could not be read (none, or the download failed): fine to show, but
# not to cache under the cover's URL.
source_color=$(ALBUM_COLOR_FALLBACK_STATUS=3 "$script_dir/album-color.sh" "$@")
color_status=$?
[[ "$source_color" =~ ^#[0-9a-fA-F]{6}$ ]] || { source_color="#756b88"; color_status=3; }

if command -v matugen >/dev/null 2>&1; then
    config=${ISLAND_MATUGEN_CONFIG:-${XDG_CONFIG_HOME:-${HOME:-}/.config}/matugen/config.toml}
    options=(--type scheme-tonal-spot --mode dark --dry-run --json hex)
    [[ -r $config ]] && options=(--config "$config" "${options[@]}")
    # --dry-run is essential here: the user's Matugen config has global
    # wallpaper, template and reload hooks. This only asks for a palette.
    matugen color hex "$source_color" "${options[@]}" || exit
else
    python3 -I - "$source_color" <<'PY' || exit
import colorsys
import json
import sys

red, green, blue = (int(sys.argv[1][i:i + 2], 16) / 255 for i in (1, 3, 5))
hue, light, saturation = colorsys.rgb_to_hls(red, green, blue)


def tone(turn, strength):
    # Light enough to read over the dark glass, whatever the cover.
    mixed = colorsys.hls_to_rgb((hue + turn) % 1, 0.8, min(0.9, saturation * strength))
    return {"default": {"color": "#" + "".join(f"{round(part * 255):02x}" for part in mixed)}}


print(json.dumps({"colors": {"primary": tone(0, 1.3), "secondary": tone(0, 0.6), "tertiary": tone(1 / 6, 0.9)}}))
PY
fi
(( color_status == 0 )) || exit 3
