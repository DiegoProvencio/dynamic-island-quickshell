#!/usr/bin/env bash
# Read-only dependency check for island-shell.
# Prints one OK / FALTA / OPCIONAL line per item. Exits 1 if a required item
# is missing, 0 otherwise. Nothing is installed, changed or started.
set -u

missing=0

ok()       { printf 'OK        %s\n' "$1"; }
falta()    { printf 'FALTA     %s\n' "$1"; missing=1; }
opcional() { printf 'OPCIONAL  %s\n' "$1"; }

# require_cmd NAME: a command the shell cannot work without.
require_cmd() {
    if command -v "$1" >/dev/null 2>&1; then ok "$1"; else falta "$1"; fi
}

# optional_cmd NAME: a command that only enables a feature.
optional_cmd() {
    if command -v "$1" >/dev/null 2>&1; then ok "$1"; else opcional "$1"; fi
}

# check_path KIND LABEL PATH: KIND is "required" or "optional".
check_path() {
    local kind=$1 label=$2 path=$3
    if [[ -e "$path" ]]; then
        ok "$label"
    elif [[ "$kind" == required ]]; then
        falta "$label ($path)"
    else
        opcional "$label ($path)"
    fi
}

echo "Comandos requeridos"
require_cmd qs
require_cmd bluetoothctl
require_cmd playerctl
require_cmd cava
require_cmd matugen
if command -v magick >/dev/null 2>&1; then
    ok "magick"
elif command -v convert >/dev/null 2>&1; then
    ok "convert (ImageMagick 6; magick no está)"
else
    falta "magick o convert (ImageMagick)"
fi
require_cmd python3
require_cmd curl
require_cmd hyprctl

echo
echo "Comandos opcionales"
optional_cmd swaync-client
optional_cmd hyprsunset
optional_cmd brightnessctl
optional_cmd pw-play
optional_cmd systemd-inhibit
optional_cmd timeout

echo
echo "Archivos, fuentes y módulos QML"
check_path optional "Sonido de aviso" /usr/share/sounds/freedesktop/stereo/complete.oga
check_path required "Módulo QML Qt5Compat/GraphicalEffects" /usr/lib/qt6/qml/Qt5Compat/GraphicalEffects
check_path required "Módulo QML Quickshell" /usr/lib/qt6/qml/Quickshell
check_path optional "Colores de Matugen" "${HOME}/.config/waybar/colors.css"
check_path optional "Configuración de Matugen" "${HOME}/.config/matugen/config.toml"

if command -v fc-list >/dev/null 2>&1; then
    families=$(fc-list : family 2>/dev/null | tr ',' '\n')
    for font in "Inter" "Noto Sans CJK JP"; do
        if grep -Fxq -- "$font" <<< "$families"; then
            ok "Fuente $font"
        else
            opcional "Fuente $font (se usará una de respaldo)"
        fi
    done
else
    opcional "Fuentes Inter y Noto Sans CJK JP (falta fc-list para comprobarlas)"
fi

if (( missing )); then
    echo
    echo "Faltan dependencias requeridas." >&2
    exit 1
fi
exit 0
