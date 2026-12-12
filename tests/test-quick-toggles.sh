#!/usr/bin/env bash
# quick-toggles.sh against mocked swaync-client and hyprctl.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
mock=$(mktemp -d)
trap 'rm -rf "$mock"' EXIT
export MOCK_DIR=$mock

cat > "$mock/swaync-client" <<'M'
#!/usr/bin/env bash
case " $* " in
    *" -dn "*) echo true > "$MOCK_DIR/dnd" ;;
    *" -df "*) echo false > "$MOCK_DIR/dnd" ;;
esac
cat "$MOCK_DIR/dnd"
M
cat > "$mock/hyprctl" <<'M'
#!/usr/bin/env bash
case "$*" in
    "hyprsunset identity get") cat "$MOCK_DIR/identity" ;;
    "hyprsunset identity") echo true > "$MOCK_DIR/identity" ;;
    "hyprsunset temperature "*) echo false > "$MOCK_DIR/identity"; echo "$3" > "$MOCK_DIR/kelvin" ;;
esac
M
chmod +x "$mock/swaync-client" "$mock/hyprctl"
echo false > "$mock/dnd"
echo true > "$mock/identity"

expect() {
    local wanted=$1; shift
    local got
    got=$(PATH="$mock:$PATH" "$root/scripts/quick-toggles.sh" "$@")
    [[ $got == "$wanted" ]] || { echo "quick-toggles $*: expected '$wanted', got '$got'"; exit 1; }
}

expect $'dnd=off\nnight=off' status
expect $'dnd=on\nnight=off' dnd on
expect $'dnd=off\nnight=off' dnd off
expect $'dnd=off\nnight=on' night on 4200
[[ $(cat "$mock/kelvin") == 4200 ]] || { echo "temperature not forwarded"; exit 1; }
expect $'dnd=off\nnight=on' night on 'x; rm'
[[ $(cat "$mock/kelvin") == 4500 ]] || { echo "invalid temperature not replaced"; exit 1; }
expect $'dnd=off\nnight=off' night off

# Services that do not answer are reported as unavailable.
printf '#!/usr/bin/env bash\nexit 1\n' > "$mock/swaync-client"
printf '#!/usr/bin/env bash\nexit 1\n' > "$mock/hyprctl"
expect $'dnd=na\nnight=na' status

# Without SwayNC, dunst and then mako.
rm "$mock/swaync-client"
cat > "$mock/dunstctl" <<'M'
#!/usr/bin/env bash
case "$1" in
    is-paused) cat "$MOCK_DIR/dunst" ;;
    set-paused) echo "$2" > "$MOCK_DIR/dunst" ;;
esac
M
cat > "$mock/makoctl" <<'M'
#!/usr/bin/env bash
case "$*" in
    mode) cat "$MOCK_DIR/mako" ;;
    "mode -a do-not-disturb") printf 'default\ndo-not-disturb\n' > "$MOCK_DIR/mako" ;;
    "mode -r do-not-disturb") echo default > "$MOCK_DIR/mako" ;;
esac
M
chmod +x "$mock/dunstctl" "$mock/makoctl"
echo false > "$mock/dunst"
echo default > "$mock/mako"
# A PATH of its own: a daemon of this machine must not answer.
tools=$(mktemp -d)
trap 'rm -rf "$mock" "$tools"' EXIT
for tool in bash env timeout cat grep; do ln -s "$(command -v "$tool")" "$tools/$tool"; done
expect_alone() {
    local wanted=$1; shift
    local got
    got=$(PATH="$mock:$tools" "$root/scripts/quick-toggles.sh" "$@")
    [[ $got == "$wanted" ]] || { echo "quick-toggles $* (alone): expected '$wanted', got '$got'"; exit 1; }
}
expect_alone $'dnd=off\nnight=na' status
expect_alone $'dnd=on\nnight=na' dnd on
expect_alone $'dnd=off\nnight=na' dnd off
rm "$mock/dunstctl"
expect_alone $'dnd=on\nnight=na' dnd on
expect_alone $'dnd=off\nnight=na' dnd off
rm "$mock/makoctl"
expect_alone $'dnd=na\nnight=na' status

echo "Quick toggles tests: PASS"
