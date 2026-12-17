#!/usr/bin/env bash
# The average colour of a cover. Usage: album-color.sh [--public] URL
# --public is for an address that a browser announced; see cover.py.
set -u -o pipefail

from_public=()
[[ "${1:-}" == --public ]] && { from_public=(--public); shift; }
art_url="${1:-}"
colors_css="${ISLAND_COLORS_CSS:-${XDG_CONFIG_HOME:-${HOME:-}/.config}/waybar/colors.css}"
fallback=$(sed -nE 's/^[[:space:]]*@define-color primary (#[[:xdigit:]]{6});.*/\1/p' "$colors_css" 2>/dev/null | head -n 1)
[[ "$fallback" =~ ^#[0-9a-fA-F]{6}$ ]] || fallback="#756b88"
# Exit status when the theme colour is printed instead of the cover's: 0 by
# default. matugen-palette.sh asks for 3 so its callers know not to cache it.
fallback_status=${ALBUM_COLOR_FALLBACK_STATUS:-0}
[[ "$fallback_status" =~ ^[0-9]{1,3}$ ]] || fallback_status=0
[[ -n "$art_url" ]] || { printf '%s\n' "$fallback"; exit "$fallback_status"; }

# Cover art can come from any web page. ImageMagick guesses the format from
# the content, so an SVG/MVG "cover" could run coders that read, delete or
# fetch files. Only known raster signatures are accepted, the decoder is
# forced with an explicit prefix, and a restrictive policy is loaded too.
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
export MAGICK_CONFIGURE_PATH="$script_dir/../assets/imagemagick"

raster_format() {
    local magic
    magic=$(head -c 12 -- "$1" 2>/dev/null | od -An -tx1 | tr -d ' \n')
    case "$magic" in
        89504e470d0a1a0a*) printf 'png' ;;
        ffd8ff*) printf 'jpeg' ;;
        474946383[79]61*) printf 'gif' ;;
        52494646????????57454250*) printf 'webp' ;;
        424d*) printf 'bmp' ;;
        *) return 1 ;;
    esac
}

# sample_file <path>: average colour of a raster image file.
sample_file() {
    local format
    format=$(raster_format "$1") || return 1
    sample_image "$format:$1[0]"
}

sample_image() {
    local image_input="$1"
    if command -v magick >/dev/null 2>&1; then
        magick -limit memory 32MiB -limit map 64MiB -limit disk 64MiB -limit time 5 \
            "$image_input" -auto-orient -thumbnail '48x48!' \
            -background "$fallback" -alpha remove -colorspace sRGB -resize '1x1!' \
            -format '%[fx:round(255*r)],%[fx:round(255*g)],%[fx:round(255*b)]' info: 2>/dev/null
    elif command -v convert >/dev/null 2>&1; then
        convert -limit memory 32MiB -limit map 64MiB -limit disk 64MiB -limit time 5 \
            "$image_input" -auto-orient -thumbnail '48x48!' \
            -background "$fallback" -alpha remove -colorspace sRGB -resize '1x1!' \
            -format '%[fx:round(255*r)],%[fx:round(255*g)],%[fx:round(255*b)]' info: 2>/dev/null
    fi
}

case "$art_url" in
    file://*)
        art_path=$(python3 -I - "$art_url" <<'PY'
import sys
from urllib.parse import unquote, urlparse

url = urlparse(sys.argv[1])
if url.scheme != "file" or url.netloc not in ("", "localhost"):
    raise SystemExit(1)
print(unquote(url.path))
PY
        ) || { printf '%s\n' "$fallback"; exit "$fallback_status"; }
        [[ -r "$art_path" ]] || { printf '%s\n' "$fallback"; exit "$fallback_status"; }
        rgb=$(sample_file "$art_path") || rgb=""
        ;;
    /*)
        [[ -r "$art_url" ]] || { printf '%s\n' "$fallback"; exit "$fallback_status"; }
        rgb=$(sample_file "$art_url") || rgb=""
        ;;
    https://*|http://*)
        # The island asks for the same cover at the same time to show it:
        # cover.py brings it once for both, and leaves nothing half done if
        # this is killed meanwhile.
        art_path=$(python3 -I "$script_dir/cover.py" ${from_public[@]+"${from_public[@]}"} "$art_url") \
            || { printf '%s\n' "$fallback"; exit "$fallback_status"; }
        rgb=$(sample_file "$art_path") || rgb=""
        ;;
    *) rgb="" ;;
esac

if [[ "$rgb" =~ ^([0-9]+),([0-9]+),([0-9]+)$ ]]; then
    red=$(( ${BASH_REMATCH[1]} < 0 ? 0 : (${BASH_REMATCH[1]} > 255 ? 255 : ${BASH_REMATCH[1]}) ))
    green=$(( ${BASH_REMATCH[2]} < 0 ? 0 : (${BASH_REMATCH[2]} > 255 ? 255 : ${BASH_REMATCH[2]}) ))
    blue=$(( ${BASH_REMATCH[3]} < 0 ? 0 : (${BASH_REMATCH[3]} > 255 ? 255 : ${BASH_REMATCH[3]}) ))
    printf '#%02x%02x%02x\n' "$red" "$green" "$blue"
else
    printf '%s\n' "$fallback"
    exit "$fallback_status"
fi
