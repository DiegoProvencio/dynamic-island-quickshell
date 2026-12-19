#!/usr/bin/env bash
# Report audio-device connection transitions using BlueZ's Connected property.
set -u -o pipefail
umask 077

if [[ -n ${XDG_RUNTIME_DIR:-} ]]; then
    state_dir="$XDG_RUNTIME_DIR/earbud-island-${UID}"
else
    cache_home=${XDG_CACHE_HOME:-$HOME/.cache}
    state_dir="$cache_home/island-shell/run"
fi
mkdir -p -- "$state_dir" 2>/dev/null || { printf 'SCAN_ERROR\n'; exit 0; }
[[ ! -L $state_dir && -O $state_dir ]] || { printf 'SCAN_ERROR\n'; exit 0; }
chmod 700 -- "$state_dir" 2>/dev/null || { printf 'SCAN_ERROR\n'; exit 0; }
current="$state_dir/connected"
next=$(mktemp "$state_dir/connected.XXXXXX" 2>/dev/null) || { printf 'SCAN_ERROR\n'; exit 0; }
trap 'rm -f -- "$next"' EXIT

prime_only=false
[[ "${1:-}" == "--prime" ]] && prime_only=true

# A failed bluetoothctl invocation must not turn a transient daemon outage into
# a false disconnect animation. Keep the last good state for the next poll.
bluetoothctl_query() {
    if command -v timeout >/dev/null 2>&1; then
        timeout --signal=TERM 3s bluetoothctl "$@"
    else
        bluetoothctl "$@"
    fi
}

device_list=$(bluetoothctl_query devices Connected 2>/dev/null) || { printf 'SCAN_ERROR\n'; exit 0; }

declare -A candidate_seen=()
declare -A candidate_names=()
candidate_addresses=()
is_device_address() {
    [[ "$1" =~ ^([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$ ]]
}
while read -r _ mac name; do
    [[ -n "${mac:-}" ]] || continue
    is_device_address "$mac" || continue
    if [[ -z "${candidate_seen[$mac]+x}" ]]; then
        candidate_seen["$mac"]=1
        candidate_addresses+=("$mac")
    fi
    candidate_names["$mac"]="${name:-}"
done <<< "$device_list"

# A paired device can temporarily disappear from `devices` while its D-Bus
# object is still queryable. Re-check addresses from the last successful scan.
if [[ -r "$current" ]]; then
    while IFS= read -r mac; do
        [[ -n "$mac" ]] || continue
        is_device_address "$mac" || continue
        if [[ -z "${candidate_seen[$mac]+x}" ]]; then
            candidate_seen["$mac"]=1
            candidate_addresses+=("$mac")
            candidate_names["$mac"]=""
        fi
    done < "$current"
fi

reported_prime=false
for mac in "${candidate_addresses[@]}"; do
    info=$(bluetoothctl_query info "$mac" 2>/dev/null) || {
        printf 'SCAN_ERROR\n'
        # An unreadable old device is unverified, not disconnected.
        if [[ -r "$current" ]] && grep -Fxq -- "$mac" "$current"; then
            printf '%s\n' "$mac" >> "$next"
        fi
        continue
    }

    grep -Eq '^[[:space:]]*Connected: yes[[:space:]]*$' <<< "$info" || continue
    is_audio=false
    grep -Eqi 'Audio Sink|Headset|Handsfree|00001108|0000110b|0000111e' <<< "$info" && is_audio=true
    # Retain a previously verified headset if BlueZ returns an incomplete UUID
    # list during profile negotiation.
    if [[ "$is_audio" == false ]] && [[ -r "$current" ]] && grep -Fxq -- "$mac" "$current"; then
        is_audio=true
    fi
    [[ "$is_audio" == true ]] || continue

    printf '%s\n' "$mac" >> "$next"
    device_name=${candidate_names[$mac]:-}
    if [[ -z "$device_name" ]]; then
        device_name=$(sed -nE 's/^[[:space:]]*Name:[[:space:]]*(.*)$/\1/p' <<< "$info" | head -n1)
    fi
    device_name=${device_name:-Bluetooth audio}
    percent=$(sed -nE \
        's/.*Battery Percentage:.*\(([0-9]+)\).*/\1/p; s/.*Percentage:[[:space:]]*([0-9]+)%?.*/\1/p' \
        <<< "$info" | head -n1)

    if [[ "$prime_only" == true ]]; then
        if [[ "$reported_prime" == false ]]; then
            printf '%s\t%s\t%s\n' "$device_name" "${percent:-}" "$mac"
            reported_prime=true
        fi
    elif ! grep -Fxq -- "$mac" "$current" 2>/dev/null; then
        printf '%s\t%s\t%s\n' "$device_name" "${percent:-}" "$mac"
    fi
done

if [[ "$prime_only" == false && -r "$current" ]]; then
    while IFS= read -r previous; do
        [[ -n "$previous" ]] || continue
        if ! grep -Fxq -- "$previous" "$next"; then
            printf 'DISCONNECTED\t%s\n' "$previous"
        fi
    done < "$current"
fi

mv -f -- "$next" "$current"
