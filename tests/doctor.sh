#!/usr/bin/env bash
# Checks what the island finds on this machine, and what it is missing for.
# Read-only: it installs, changes and starts nothing. Exits 1 if something it
# cannot run without is missing, 0 otherwise.
set -u

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# The oldest Quickshell with everything the island imports.
needs_quickshell=0.3.0
# The blur, and the first that no longer reads hyprland.conf.
needs_hyprland=0.57.0

missing=()
absent=()

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    green=$'\e[32m' red=$'\e[31m' dim=$'\e[2m' bold=$'\e[1m' plain=$'\e[0m'
else
    green= red= dim= bold= plain=
fi

title() { printf '\n%s%s%s\n' "$bold" "$1" "$plain"; }
found() { printf '  %sok%s        %-18s %s%s%s\n' "$green" "$plain" "$1" "$dim" "$2" "$plain"; }

# lacking KIND KEY LABEL PURPOSE: the line of something missing.
lacking() {
    local kind=$1 key=$2 label=$3 purpose=$4
    if [[ $kind == required ]]; then
        printf '  %sMISSING%s   %-18s %s\n' "$red" "$plain" "$label" "$purpose"
        missing+=("$key")
    else
        printf '  %soptional%s  %-18s %s\n' "$dim" "$plain" "$label" "$purpose"
        absent+=("$key")
    fi
}

# command_for KIND KEY PURPOSE NAME…: satisfied by the first NAME installed.
command_for() {
    local kind=$1 key=$2 purpose=$3 name
    shift 3
    for name in "$@"; do
        command -v "$name" >/dev/null 2>&1 || continue
        found "$name" "$purpose"
        return
    done
    lacking "$kind" "$key" "$1" "$purpose"
}

# older VERSION THAN: whether VERSION comes before THAN.
older() { [[ $1 != "$2" && $(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n 1) == "$1" ]]; }

module_for() {
    local key=$1 path=$2 label=$3 purpose=$4 folder folders
    IFS=: read -ra folders <<< "$modules:${QML_IMPORT_PATH:-}:${QML2_IMPORT_PATH:-}:${NIXPKGS_QT6_QML_IMPORT_PATH:-}"
    for folder in "${folders[@]}"; do
        [[ -n "$folder" && -e "$folder/$path" ]] || continue
        found "$label" "$purpose"
        return
    done
    # NixOS keeps each module apart, wrapped into qs: not seeing one, or no
    # folder at all, says nothing, and must not stop install.sh.
    if command -v qs >/dev/null 2>&1 && [[ $family == nix || -z "$modules" ]]; then
        printf '  %snote%s      %-18s %s\n' "$dim" "$plain" "$label" "could not be checked; qs log will say if it is missing"
    else
        lacking required "$key" "$label" "$purpose"
    fi
}

font_for() {
    local key=$1 name=$2 purpose=$3
    if grep -Fxq -- "$name" <<< "$families"; then
        found "$name" "$purpose"
    else
        lacking optional "$key" "$name" "$purpose"
    fi
}

distribution=$(. /etc/os-release 2>/dev/null; printf '%s %s' "${ID:-}" "${ID_LIKE:-}")
case " $distribution " in
    *" arch "*) family=arch install="sudo pacman -S --needed" ;;
    *" fedora "* | *" rhel "*) family=fedora install="sudo dnf install" ;;
    *" debian "* | *" ubuntu "*) family=debian install="sudo apt install" ;;
    *" nixos "*) family=nix install="add to environment.systemPackages:" ;;
    *) family= install= ;;
esac

title "Needed to run"
command_for required quickshell "the shell itself" qs quickshell
if command -v qs >/dev/null 2>&1; then
    version=$(qs --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n 1)
    if [[ -n "$version" ]] && older "$version" "$needs_quickshell"; then
        lacking required quickshell "qs $version" "too old: $needs_quickshell or newer is needed"
    fi
fi
modules=$("$root/tests/qt-tool.sh" qml) || modules=
module_for qt5compat Qt5Compat/GraphicalEffects "Qt5Compat" "shadows and masks"
module_for quickshell Quickshell/Networking "Quickshell modules" "Wi-Fi, Bluetooth, sound, battery"
command_for required python3 "lyrics, cover colours, earbuds" python3
command_for required bash "the helper scripts" bash

title "Compositor"
version=
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    found "Hyprland" "workspaces, gestures, full screen"
    version=$(hyprctl version 2>/dev/null | grep -oE '^Hyprland [0-9]+\.[0-9]+(\.[0-9]+)?' | head -n 1)
else
    printf '  %snote%s      %-18s %s\n' "$dim" "$plain" "no Hyprland here" "it runs, without workspaces: it rests on the clock"
fi
# From a console too: it may be why the island did not start.
if [[ -z "$version" ]] && command -v Hyprland >/dev/null 2>&1; then
    version=$(Hyprland --version 2>/dev/null | grep -oE '^Hyprland [0-9]+\.[0-9]+(\.[0-9]+)?' | head -n 1)
fi
version=${version#Hyprland }
if [[ -n "$version" ]]; then
    hypr=${XDG_CONFIG_HOME:-${HOME:-}/.config}/hypr
    if older "$version" "$needs_hyprland"; then
        printf '  %snote%s      %-18s %s\n' "$dim" "$plain" "Hyprland $version" "older than ${needs_hyprland%.0}: no blur (docs/hyprland.md)"
    elif [[ -e $hypr/hyprland.conf && ! -e $hypr/hyprland.lua ]]; then
        printf '  %snote%s      %-18s %s\n' "$dim" "$plain" "hyprland.conf" "Hyprland $version does not read it: use hyprland.lua (docs/hyprland.md)"
    fi
fi

title "Optional: each one adds something"
command_for optional bluez-utils "earbuds and headphones" bluetoothctl
command_for optional cava "the spectrum in the player" cava
command_for optional imagemagick "colours from the cover" magick convert
command_for optional matugen "richer colours from the cover and the wallpaper" matugen
command_for optional networkmanager "Wi-Fi" nmcli
command_for optional upower "the batteries" upower
command_for optional power-profiles "power modes" powerprofilesctl tuned-ppd
command_for optional libsecret "Google Calendar" secret-tool
command_for optional brightness "the brightness slider" brightnessctl busctl
command_for optional notifications "do not disturb" swaync-client dunstctl makoctl
command_for optional hyprsunset "night light" hyprsunset
# Installed is not enough: night light talks to the one that is running.
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprsunset >/dev/null 2>&1 \
    && command -v pgrep >/dev/null 2>&1 && ! pgrep -x hyprsunset >/dev/null 2>&1; then
    printf '  %snote%s      %-18s %s\n' "$dim" "$plain" "hyprsunset" "not running: start it with Hyprland (docs/hyprland.md)"
fi
command_for optional pipewire-audio "the timer's sound" pw-play paplay ogg123 mpv
command_for optional systemd "keeping the screen awake" systemd-inhibit
command_for optional systemd "lyrics in step with the player" busctl

title "Fonts"
if command -v fc-list >/dev/null 2>&1; then
    families=$(fc-list : family 2>/dev/null | tr ',' '\n')
    font_for inter "Inter" "the interface; another one stands in"
    font_for noto-cjk "Noto Sans CJK JP" 'only for "workspaceLabels": "kanji"'
else
    printf '  %snote%s      %s\n' "$dim" "$plain" "fc-list is not installed: fonts not checked"
fi

# ── How to install what is missing ──────────────────────────────────────────
# package KEY: its package in this distribution; "@…" is a note, not a package.
package() {
    case $family:$1 in
        arch:quickshell | nix:quickshell) echo quickshell ;;
        *:quickshell) echo "@quickshell: see https://quickshell.org/docs/guide/install-setup" ;;
        arch:qt5compat) echo qt6-5compat ;;
        fedora:qt5compat) echo qt6-qt5compat ;;
        debian:qt5compat) echo qml6-module-qt5compat-graphicaleffects ;;
        nix:qt5compat) echo qt6.qt5compat ;;
        arch:python3) echo python ;;
        arch:bluez-utils) echo bluez-utils ;;
        *:bluez-utils) echo bluez ;;
        fedora:imagemagick) echo ImageMagick ;;
        arch:matugen | nix:matugen) echo matugen ;;
        *:matugen) echo "@matugen: see https://github.com/InioX/matugen" ;;
        *:brightness) echo brightnessctl ;;
        *:notifications) echo "@do not disturb needs SwayNC, dunst or mako" ;;
        arch:hyprsunset | nix:hyprsunset) echo hyprsunset ;;
        *:hyprsunset) echo "@hyprsunset: see https://github.com/hyprwm/hyprsunset" ;;
        arch:pipewire-audio) echo pipewire-audio ;;
        fedora:pipewire-audio) echo pipewire-utils ;;
        debian:pipewire-audio) echo pipewire-bin ;;
        nix:pipewire-audio) echo pipewire ;;
        *:systemd) ;;
        arch:inter) echo inter-font ;;
        fedora:inter) echo rsms-inter-fonts ;;
        debian:inter) echo fonts-inter ;;
        arch:noto-cjk) echo noto-fonts-cjk ;;
        fedora:noto-cjk) echo google-noto-sans-cjk-fonts ;;
        debian:noto-cjk) echo fonts-noto-cjk ;;
        nix:noto-cjk) echo noto-fonts-cjk-sans ;;
        nix:networkmanager) echo "@Wi-Fi: set networking.networkmanager.enable = true" ;;
        nix:upower) echo "@batteries: set services.upower.enable = true" ;;
        nix:power-profiles) echo "@power modes: set services.power-profiles-daemon.enable = true" ;;
        fedora:networkmanager) echo NetworkManager ;;
        debian:networkmanager) echo network-manager ;;
        fedora:power-profiles) echo tuned-ppd ;;
        *:power-profiles) echo power-profiles-daemon ;;
        debian:libsecret) echo libsecret-tools ;;
        *) echo "$1" ;;
    esac
}

# suggest HEADING KEY…: the command that installs them, and what has no package.
suggest() {
    local heading=$1 key name packages=() notes=()
    shift
    while IFS= read -r key; do
        name=$(package "$key")
        case $name in
            "") ;;
            @*) notes+=("${name#@}") ;;
            *) packages+=("$name") ;;
        esac
    done < <(printf '%s\n' "$@" | sort -u)
    (( ${#packages[@]} + ${#notes[@]} )) || return 0
    printf '\n%s\n' "$heading"
    (( ${#packages[@]} )) && printf '  %s\n' "${install:+$install }${packages[*]}"
    (( ${#notes[@]} )) && printf '  %s\n' "${notes[@]}"
    return 0
}

(( ${#absent[@]} )) && suggest "To get everything:" "${absent[@]}"
if (( ${#missing[@]} )); then
    suggest "${red}The island cannot run yet.${plain} Install:" "${missing[@]}"
    exit 1
fi
printf '\n%sReady.%s\n' "$green" "$plain"
