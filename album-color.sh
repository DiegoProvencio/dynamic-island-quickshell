#!/usr/bin/env bash
set -u -o pipefail

art_url="${1:-}"
colors_css="${HOME:-}/.config/waybar/colors.css"
fallback=$(sed -nE 's/^[[:space:]]*@define-color primary (#[[:xdigit:]]{6});.*/\1/p' "$colors_css" 2>/dev/null | head -n 1)
[[ "$fallback" =~ ^#[0-9a-fA-F]{6}$ ]] || fallback="#756b88"
[[ -n "$art_url" ]] || { printf '%s\n' "$fallback"; exit 0; }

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
        art_path=$(python3 - "$art_url" <<'PY'
import sys
from urllib.parse import unquote, urlparse

url = urlparse(sys.argv[1])
if url.scheme != "file" or url.netloc not in ("", "localhost"):
    raise SystemExit(1)
print(unquote(url.path))
PY
        ) || { printf '%s\n' "$fallback"; exit 0; }
        [[ -r "$art_path" ]] || { printf '%s\n' "$fallback"; exit 0; }
        rgb=$(sample_image "${art_path}[0]") || rgb=""
        ;;
    /*)
        [[ -r "$art_url" ]] || { printf '%s\n' "$fallback"; exit 0; }
        rgb=$(sample_image "${art_url}[0]") || rgb=""
        ;;
    https://*|http://*)
        if command -v curl >/dev/null 2>&1; then
            safe_url=$(python3 - "$art_url" <<'PY'
import sys
from urllib.parse import urlsplit

url = urlsplit(sys.argv[1])
if url.scheme not in ("http", "https") or not url.hostname or url.username or url.password:
    raise SystemExit(1)
print(sys.argv[1])
PY
            ) || { printf '%s\n' "$fallback"; exit 0; }
            rgb=$(curl -q -fsSL --max-time 8 --max-filesize 12582912 \
                --proto '=http,https' --proto-redir '=http,https' -- "$safe_url" \
                | sample_image '-[0]') || rgb=""
        else
            rgb=""
        fi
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
fi
