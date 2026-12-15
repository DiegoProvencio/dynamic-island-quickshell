#!/usr/bin/env bash
# The picture behind the windows, for the overview.
# Usage: wallpaper.sh MONITOR [PATH|auto]
# Prints when it changed and its path, or nothing. It asks whichever program
# shows it; each one tells it in its own way.
set -u

screen=${1:-}

found() {
    local file=${1/#\~/${HOME:-}}
    [[ $file == /* && -f $file && -r $file ]] || return 1
    file=$(realpath -- "$file") || return 1
    printf '%s %s\n' "$(stat -c %Y -- "$file")" "$file"
    exit 0
}
ask() { command -v "$1" >/dev/null 2>&1 && timeout 1 "$@" 2>/dev/null; }

[[ ${2:-auto} == auto ]] || { found "${2/#\$HOME/${HOME:-}}"; exit 0; }

# awww and its former self: "[: ]eDP-1: 1920x1080, … displaying: image: /path".
for program in awww swww; do
    while IFS= read -r line; do
        [[ $line == *"image: "* ]] || continue
        [[ -z $screen || ${line#: } == "$screen: "* ]] && found "${line#*image: }"
    done < <(ask "$program" query)
done
# hyprpaper: "eDP-1 = /path", with no name for the one of every monitor.
while IFS= read -r line; do
    [[ $line == *" = "* ]] || continue
    [[ -z $screen || ${line%% = *} == "$screen" || $line == " = "* ]] && found "${line#* = }"
done < <(ask hyprctl hyprpaper listactive)
found "$(ask wpaperctl get-wallpaper "$screen")"
# swaybg only says it in its own arguments: -o MONITOR -i PATH, in groups.
for pid in $(pgrep -x swaybg 2>/dev/null); do
    output='*'
    mapfile -d '' -t words < "/proc/$pid/cmdline" 2>/dev/null || continue
    for (( k = 1; k < ${#words[@]}; k++ )); do
        case ${words[k]} in
            -o|--output) output=${words[k + 1]:-} ;;
            -i|--image) [[ $output == '*' || -z $screen || $output == "$screen" ]] && found "${words[k + 1]:-}" ;;
        esac
    done
done
# What a chooser left written.
config=${XDG_CONFIG_HOME:-${HOME:-}/.config}/waypaper/config.ini
[[ -r $config ]] && found "$(sed -n 's/^wallpaper *= *//p' "$config" | head -n 1)"
exit 0
