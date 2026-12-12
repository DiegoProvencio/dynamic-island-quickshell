#!/usr/bin/env bash
# The sound of a finished timer: the desktop's own "complete", with whatever
# can play it. Silent if there is nothing.
set -u

file=
IFS=: read -ra folders <<< "${XDG_DATA_HOME:-${HOME:-}/.local/share}:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
for folder in "${folders[@]}" /usr/share; do
    file=$folder/sounds/freedesktop/stereo/complete.oga
    [[ -r $file ]] && break
done
[[ -r $file ]] || exit 0
for player in pw-play paplay ogg123 mpv; do
    command -v "$player" >/dev/null 2>&1 || continue
    case $player in
        ogg123) exec ogg123 -q "$file" ;;
        mpv) exec mpv --no-config --really-quiet --no-video "$file" ;;
        *) exec "$player" "$file" ;;
    esac
done
