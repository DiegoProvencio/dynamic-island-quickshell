#!/usr/bin/env bash
# The wallpaper is found with whatever shows it, and only if it is there.
set -euo pipefail

script=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/scripts/wallpaper.sh
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
mkdir -p "$tmp_dir/bin" "$tmp_dir/home/.config/waypaper"
touch "$tmp_dir/home/one.png" "$tmp_dir/home/with space.png"
for tool in bash stat realpath timeout sed head; do ln -s "$(command -v "$tool")" "$tmp_dir/bin/"; done

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
says() { printf '#!/usr/bin/env bash\nprintf "%%s\\n" %s\n' "$2" > "$tmp_dir/bin/$1"; chmod +x "$tmp_dir/bin/$1"; }
look() { env -i HOME="$tmp_dir/home" PATH="$tmp_dir/bin" "$tmp_dir/bin/bash" "$script" "$@" 2>/dev/null | sed 's/^[0-9]* //'; }
is() { [[ "$(look "${@:3}")" == "$2" ]] || fail "$1: $(look "${@:3}")"; }

one=$tmp_dir/home/one.png spaced="$tmp_dir/home/with space.png"
is "nothing to ask" "" eDP-1
is "a path of one's own" "$one" eDP-1 '~/one.png'
is "a path that is not there" "" eDP-1 /no/such.png
printf '[Settings]\nwallpaper = ~/one.png\n' > "$tmp_dir/home/.config/waypaper/config.ini"
is "Waypaper" "$one" eDP-1
says hyprctl "\"HDMI-A-1 = $one\" \"eDP-1 = $spaced\""
is "hyprpaper, by monitor" "$spaced" eDP-1
says swww "\"HDMI-A-1: 1x1, scale: 1, currently displaying: image: $spaced\" \"eDP-1: 1x1, scale: 1, currently displaying: image: $one\""
is "swww" "$one" eDP-1
says awww "\": eDP-1: 1x1, scale: 1, currently displaying: image: $spaced\""
is "awww" "$spaced" eDP-1
says awww "\": eDP-1: 1x1, scale: 1, currently displaying: color: 000000\""
is "a plain colour falls through" "$one" eDP-1
printf 'Wallpaper tests: PASS\n'
