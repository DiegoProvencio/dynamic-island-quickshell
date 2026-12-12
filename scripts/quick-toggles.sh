#!/usr/bin/env bash
# Quick toggles for the control centre that have no native Quickshell service.
#   quick-toggles.sh status            -> "dnd=<on|off|na>" and "night=<on|off|na>"
#   quick-toggles.sh dnd   on|off      -> do-not-disturb of SwayNC, dunst or mako
#                                         (mako: its mode "do-not-disturb")
#   quick-toggles.sh night on|off [K]  -> hyprsunset colour temperature
set -u
shopt -s extglob

limit() {
    if command -v timeout >/dev/null 2>&1; then timeout 2 "$@"; else "$@"; fi
}

# Whether notifications are silenced: "true", "false" or nothing if the
# program is missing or does not answer.
silenced() {
    local modes
    case $1 in
        swaync) limit swaync-client -sw -D 2>/dev/null ;;
        dunst) limit dunstctl is-paused 2>/dev/null ;;
        mako)
            modes=$(limit makoctl mode 2>/dev/null) || return
            if grep -qx do-not-disturb <<< "$modes"; then echo true; else echo false; fi
            ;;
    esac
}

# The notification daemon that answers, "" if none does.
daemon() {
    local name
    for name in swaync:swaync-client dunst:dunstctl mako:makoctl; do
        command -v "${name#*:}" >/dev/null 2>&1 || continue
        [[ $(silenced "${name%:*}") == *@(true|false)* ]] && { echo "${name%:*}"; return; }
    done
}

set_dnd() {
    case $(daemon):$1 in
        swaync:on) limit swaync-client -sw -dn ;;
        swaync:off) limit swaync-client -sw -df ;;
        dunst:on) limit dunstctl set-paused true ;;
        dunst:off) limit dunstctl set-paused false ;;
        mako:on) limit makoctl mode -a do-not-disturb ;;
        mako:off) limit makoctl mode -r do-not-disturb ;;
    esac >/dev/null 2>&1
}

status() {
    local dnd=na night=na value
    case $(silenced "$(daemon)") in
        *true*) dnd=on ;;
        *false*) dnd=off ;;
    esac
    if command -v hyprctl >/dev/null 2>&1; then
        value=$(limit hyprctl hyprsunset identity get 2>/dev/null)
        case $value in
            *true*) night=off ;;
            *false*) night=on ;;
        esac
    fi
    printf 'dnd=%s\nnight=%s\n' "$dnd" "$night"
}

case "${1:-status}:${2:-}" in
    status:*) ;;
    dnd:on|dnd:off) set_dnd "$2" ;;
    night:on)
        kelvin=${3:-4500}
        [[ $kelvin =~ ^[0-9]{4,5}$ ]] || kelvin=4500
        limit hyprctl hyprsunset temperature "$kelvin" >/dev/null 2>&1
        ;;
    night:off) limit hyprctl hyprsunset identity >/dev/null 2>&1 ;;
    *) echo "usage: quick-toggles.sh status | dnd on|off | night on|off [kelvin]" >&2; exit 2 ;;
esac
status
