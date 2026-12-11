#!/usr/bin/env bash
# Quick toggles for the control centre that have no native Quickshell service.
#   quick-toggles.sh status            -> "dnd=<on|off|na>" and "night=<on|off|na>"
#   quick-toggles.sh dnd   on|off      -> SwayNC do-not-disturb
#   quick-toggles.sh night on|off [K]  -> hyprsunset colour temperature
set -u

limit() {
    if command -v timeout >/dev/null 2>&1; then timeout 2 "$@"; else "$@"; fi
}

status() {
    local dnd=na night=na value
    if command -v swaync-client >/dev/null 2>&1; then
        value=$(limit swaync-client -sw -D 2>/dev/null)
        case $value in
            *true*) dnd=on ;;
            *false*) dnd=off ;;
        esac
    fi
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
    dnd:on) limit swaync-client -sw -dn >/dev/null 2>&1 ;;
    dnd:off) limit swaync-client -sw -df >/dev/null 2>&1 ;;
    night:on)
        kelvin=${3:-4500}
        [[ $kelvin =~ ^[0-9]{4,5}$ ]] || kelvin=4500
        limit hyprctl hyprsunset temperature "$kelvin" >/dev/null 2>&1
        ;;
    night:off) limit hyprctl hyprsunset identity >/dev/null 2>&1 ;;
    *) echo "usage: quick-toggles.sh status | dnd on|off | night on|off [kelvin]" >&2; exit 2 ;;
esac
status
