#!/usr/bin/env bash
# The sound of a finished timer, with whatever can play it. Silent if there is
# nothing. It is replaced by the player, so ending it ends the sound.
set -u

file=$(dirname -- "$(realpath -- "${BASH_SOURCE[0]}")")/../assets/sounds/timer.oga
[[ -r $file ]] || exit 0
for player in pw-play paplay ogg123 mpv; do
    command -v "$player" >/dev/null 2>&1 || continue
    case $player in
        ogg123) exec ogg123 -q "$file" ;;
        mpv) exec mpv --no-config --really-quiet --no-video "$file" ;;
        *) exec "$player" "$file" ;;
    esac
done
