#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
mkdir -p "$tmp_dir/bin" "$tmp_dir/runtime"

cat > "$tmp_dir/bin/bluetoothctl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
state_file=${MOCK_BLUETOOTH_STATE:?}

if [[ ${1:-} == devices && ${2:-} == Connected ]]; then
    [[ ${MOCK_HANG_DEVICES:-0} != 1 ]] || sleep 5
    [[ ${MOCK_FAIL_DEVICES:-0} != 1 ]] || exit 1
    while IFS=$'\t' read -r address name connected _battery _audio listed; do
        [[ -n "$address" ]] || continue
        [[ "$connected" == yes && "$listed" == yes ]] && printf 'Device %s %s\n' "$address" "$name"
    done < "$state_file"
    exit 0
fi

if [[ ${1:-} == info && -n ${2:-} ]]; then
    [[ ${MOCK_FAIL_INFO:-} != "$2" ]] || exit 1
    while IFS=$'\t' read -r address name connected battery audio _listed; do
        [[ "$address" == "$2" ]] || continue
        printf '\tName: %s\n\tConnected: %s\n' "$name" "$connected"
        [[ "$audio" == yes ]] && printf 'UUID: Audio Sink\n'
        [[ "$battery" != - ]] && printf 'Battery Percentage: 0x%s (%s)\n' "$(printf '%02x' "$battery")" "$battery"
        exit 0
    done < "$state_file"
fi
exit 1
MOCK
chmod +x "$tmp_dir/bin/bluetoothctl"

export PATH="$tmp_dir/bin:$PATH"
export XDG_RUNTIME_DIR="$tmp_dir/runtime"
export MOCK_BLUETOOTH_STATE="$tmp_dir/devices.tsv"

assert_equal() {
    local expected=$1 actual=$2 context=$3
    if [[ "$expected" != "$actual" ]]; then
        printf 'FAIL: %s\nexpected: <%s>\nactual:   <%s>\n' "$context" "$expected" "$actual" >&2
        exit 1
    fi
}

audio_a='AA:BB:CC:00:00:01'
audio_b='AA:BB:CC:00:00:02'
non_audio='AA:BB:CC:00:00:03'

printf '%s\t%s\tyes\t100\tyes\tyes\n%s\t%s\tno\t-\tyes\tyes\n%s\t%s\tyes\t-\tno\tyes\n%s\t%s\tyes\t-\tyes\tyes\n' \
    "$audio_a" 'Example Buds Pro' "$audio_b" 'Spare Buds' "$non_audio" 'Keyboard' '-h' 'Malformed device' > "$MOCK_BLUETOOTH_STATE"
prime=$("$project_dir/scripts/earbud-island-watch.sh" --prime)
assert_equal $'Example Buds Pro\t100\tAA:BB:CC:00:00:01' "$prime" 'initial scan reports first connected audio device'

current_file="$XDG_RUNTIME_DIR/earbud-island-$UID/connected"
if grep -Fxq -- '-h' "$current_file"; then
    printf 'FAIL: malformed device address entered saved state\n' >&2
    exit 1
fi
before_failure=$(cat "$current_file")
device_failure=$(MOCK_FAIL_DEVICES=1 "$project_dir/scripts/earbud-island-watch.sh")
assert_equal 'SCAN_ERROR' "$device_failure" 'controller failure is surfaced without a false transition'
assert_equal "$before_failure" "$(cat "$current_file")" 'controller failure preserves last good state'

timeout_failure=$(MOCK_HANG_DEVICES=1 "$project_dir/scripts/earbud-island-watch.sh")
assert_equal 'SCAN_ERROR' "$timeout_failure" 'hung controller query is bounded by timeout'
assert_equal "$before_failure" "$(cat "$current_file")" 'timed-out query preserves last good state'

mkdir "$tmp_dir/not-a-directory"
touch "$tmp_dir/not-a-directory/blocked"
runtime_failure=$(XDG_RUNTIME_DIR="$tmp_dir/not-a-directory/blocked" "$project_dir/scripts/earbud-island-watch.sh")
assert_equal 'SCAN_ERROR' "$runtime_failure" 'runtime-state directory failure keeps initial scan pending'

cache_home="$tmp_dir/cache home"
mkdir -p "$cache_home"
unset XDG_RUNTIME_DIR
XDG_CACHE_HOME="$cache_home" "$project_dir/scripts/earbud-island-watch.sh" --prime >/dev/null
cache_state="$cache_home/island-shell/run"
[[ -d $cache_state && ! -L $cache_state && $(stat -c '%a' "$cache_state") == 700 ]] || {
    echo 'FAIL: cache state directory is not private' >&2; exit 1;
}
other_state="$tmp_dir/other-state"
mkdir "$other_state"
runtime_bad="$tmp_dir/runtime-bad"
mkdir "$runtime_bad"
ln -s "$other_state" "$runtime_bad/earbud-island-$UID"
linked=$(XDG_RUNTIME_DIR="$runtime_bad" "$project_dir/scripts/earbud-island-watch.sh" --prime)
assert_equal 'SCAN_ERROR' "$linked" 'symlinked runtime state is rejected'
export XDG_RUNTIME_DIR="$tmp_dir/runtime"

info_failure=$(MOCK_FAIL_INFO="$audio_a" "$project_dir/scripts/earbud-island-watch.sh")
assert_equal 'SCAN_ERROR' "$info_failure" 'temporary per-device lookup failure is surfaced'
assert_equal "$before_failure" "$(cat "$current_file")" 'lookup failure preserves last good state'

unchanged=$("$project_dir/scripts/earbud-island-watch.sh")
assert_equal '' "$unchanged" 'stable connection does not report duplicate events'

printf '%s\t%s\tyes\t100\tyes\tyes\n%s\t%s\tyes\t80\tyes\tyes\n%s\t%s\tyes\t-\tno\tyes\n' \
    "$audio_a" 'Example Buds Pro' "$audio_b" 'Spare Buds' "$non_audio" 'Keyboard' > "$MOCK_BLUETOOTH_STATE"
connected=$("$project_dir/scripts/earbud-island-watch.sh")
assert_equal $'Spare Buds\t80\tAA:BB:CC:00:00:02' "$connected" 'new audio device is reported once'

printf '%s\t%s\tno\t100\tyes\tno\n%s\t%s\tyes\t80\tyes\tyes\n%s\t%s\tyes\t-\tno\tyes\n' \
    "$audio_a" 'Example Buds Pro' "$audio_b" 'Spare Buds' "$non_audio" 'Keyboard' > "$MOCK_BLUETOOTH_STATE"
disconnected=$("$project_dir/scripts/earbud-island-watch.sh")
assert_equal $'DISCONNECTED\tAA:BB:CC:00:00:01' "$disconnected" 'connection loss is reported while another headset stays connected'

printf '%s\t%s\tno\t100\tyes\tno\n%s\t%s\tno\t80\tyes\tno\n%s\t%s\tyes\t-\tno\tyes\n' \
    "$audio_a" 'Example Buds Pro' "$audio_b" 'Spare Buds' "$non_audio" 'Keyboard' > "$MOCK_BLUETOOTH_STATE"
disconnected_b=$("$project_dir/scripts/earbud-island-watch.sh")
assert_equal $'DISCONNECTED\tAA:BB:CC:00:00:02' "$disconnected_b" 'second disconnect is independently reported'

printf '%s\t%s\tyes\t100\tyes\tyes\n%s\t%s\tno\t80\tyes\tno\n%s\t%s\tyes\t-\tno\tyes\n' \
    "$audio_a" 'Example Buds Pro' "$audio_b" 'Spare Buds' "$non_audio" 'Keyboard' > "$MOCK_BLUETOOTH_STATE"
reconnected=$("$project_dir/scripts/earbud-island-watch.sh")
assert_equal $'Example Buds Pro\t100\tAA:BB:CC:00:00:01' "$reconnected" 'reconnection is reported after the state returns'

printf 'Bluetooth watcher transition tests: PASS\n'
