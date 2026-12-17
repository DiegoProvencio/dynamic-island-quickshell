#!/usr/bin/env bash
# Sets the island up for this user. It needs no root, it can be run again at
# any time and it never touches the configuration of other programs:
#
#   1. checks what is installed (tests/doctor.sh);
#   2. links this folder as ~/.config/quickshell/island-shell, so that
#      `qs -c island-shell` finds it;
#   3. creates ~/.config/island-shell/config.json, if there is none, for your
#      own settings;
#   4. prints the line that starts the island with Hyprland, for you to add.
#
# Usage: ./install.sh [--uninstall]
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# With sudo it would all go to root's home, or leave root's files in yours.
if (( EUID == 0 )) && [[ -n ${SUDO_USER:-}${DOAS_USER:-} || $(stat -c %u -- "${HOME:-/root}" 2>/dev/null) != 0 ]]; then
    printf 'Run this as yourself, without sudo: the island is set up for one user.\n' >&2
    exit 1
fi
config=${XDG_CONFIG_HOME:-$HOME/.config}
link=$config/quickshell/island-shell
settings=$config/island-shell/config.json

say() { printf '%s\n' "$*"; }

uninstall() {
    if [[ -L $link && $(readlink -f -- "$link") == "$root" ]]; then
        unlink -- "$link"
        say "Removed the link $link"
    else
        say "There was no link of this copy at $link"
    fi
    say "Your settings stay in $settings, and this folder where it is."
    say "Take the island's line out of your Hyprland configuration if you added it."
}

install_island() {
    if ! "$root/tests/doctor.sh"; then
        say ""
        say "Install what is missing and run ./install.sh again."
        exit 1
    fi

    say ""
    mkdir -p -- "$config/quickshell" "$config/island-shell"
    if [[ -e $link || -L $link ]]; then
        if [[ $(readlink -f -- "$link") != "$root" ]]; then
            say "$link already exists and is not this copy: left as it is."
            say "Move it away and run ./install.sh again to use this one."
            exit 1
        fi
        say "Already linked: $link"
    else
        ln -s -- "$root" "$link"
        say "Linked: $link"
    fi

    if [[ -e $settings || -L $settings ]]; then
        say "Settings already exist: $settings"
    else
        # Only what people change most; the rest keeps following the defaults.
        cat > "$settings" <<'JSON'
{
    "barMode": true,
    "barScale": 1.15,
    "workspaceLabels": "numbers"
}
JSON
        say "Created your settings: $settings"
    fi
    say "Every option is in $root/docs/configuration.md"

    say ""
    # With a shell.qml of its own there, Quickshell does not look in its folders.
    local run="qs -c island-shell"
    if [[ -e $config/quickshell/shell.qml ]]; then
        say "$config/quickshell/shell.qml hides the names next to it: use the path."
        run="qs -p $(printf %q "$link")"
    fi
    say "Try it:"
    say "  $run"
    say ""
    say "Start it with the session, adding this to $config/hypr/hyprland.lua:"
    say "  hl.on(\"hyprland.start\", function() hl.exec_cmd(\"${run//\\/\\\\}\") end)"
    say "Hyprland 0.56 or earlier, with hyprland.conf:"
    say "  exec-once = $run"
}

case "${1:-}" in
    "") install_island ;;
    --uninstall) uninstall ;;
    *) say "Usage: ./install.sh [--uninstall]" >&2; exit 2 ;;
esac
