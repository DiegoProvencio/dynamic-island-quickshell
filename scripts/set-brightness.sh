#!/usr/bin/env bash
# Sets the screen's brightness. Usage: set-brightness.sh DEVICE PERCENT
# With brightnessctl or, without it, by asking logind, which lets whoever sits
# at the session do it.
set -u

device=${1:-} percent=${2:-}
[[ $device =~ ^[A-Za-z0-9_.:-]+$ && $percent =~ ^[0-9]{1,3}$ ]] || exit 2
(( percent >= 1 && percent <= 100 )) || exit 2

if command -v brightnessctl >/dev/null 2>&1; then
    exec brightnessctl -q -d "$device" set "$percent%"
fi
read -r maximum < "/sys/class/backlight/$device/max_brightness" || exit 1
exec busctl call org.freedesktop.login1 /org/freedesktop/login1/session/auto \
    org.freedesktop.login1.Session SetBrightness ssu backlight "$device" "$(( maximum * percent / 100 ))"
