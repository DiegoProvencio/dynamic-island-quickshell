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

echo "Quick toggles tests: PASS"
