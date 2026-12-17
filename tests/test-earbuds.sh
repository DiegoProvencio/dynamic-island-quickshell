#!/usr/bin/env bash
# Offline checks for earbuds.py: frames, what each reply means and what is
# remembered. Nothing is sent over Bluetooth.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
cache=$(mktemp -d)
trap 'rm -rf "$cache"' EXIT

for address in "" "nonsense" "00:00:00:00:00"; do
    if output=$(python3 -I "$root/scripts/earbuds.py" "$address" < /dev/null); then
        echo "a bad address should fail: '$address'"; exit 1
    fi
    [[ -z $output ]] || { echo "a bad address should print nothing: $output"; exit 1; }
done

XDG_CACHE_HOME="$cache" EARBUDS_ROOT="$root/scripts" python3 -I - <<'PY' || exit 1
import os, sys, time
sys.dont_write_bytecode = True
sys.path.insert(0, os.environ["EARBUDS_ROOT"])
import earbuds

def check(label, got, want):
    if got != want:
        print(f"{label}: got {got!r}, want {want!r}")
        sys.exit(1)

# Recorded from realme Buds Air6 Pro: both worn, case closed, ambient sound.
wear_push = bytes.fromhex("aa0f0000040286080002030103020303 04".replace(" ", ""))
battery_push = bytes.fromhex("aa0f00000402870800010301500250 0300".replace(" ", ""))
battery = bytes.fromhex("aa0f000006810008000003015002500300")
noise = bytes.fromhex("aa0b00000c8102040000010102")

check("request", earbuds.frame(earbuds.BATTERY, 0).hex(), "aa07000006010000" + "00")
check("channel", earbuds.channel_in(bytes.fromhex("360014360011090004350c35031901003505190003080f")), 15)
check("no channel", earbuds.channel_in(b"\x36\x00\x00"), None)

state = {}
frames, rest = earbuds.split_frames(b"\x00\x01" + wear_push + battery_push + battery + noise[:5])
check("frames", [command for command, _ in frames], [0x0204, 0x0204, 0x8106])
check("split frame", rest, noise[:5])
frames += earbuds.split_frames(rest + noise[5:])[0]
for command, payload in frames:
    check(f"{command:#x} is understood", earbuds.apply(state, command, payload), True)
bud = {"place": "ear", "level": 80, "charging": False}
check("state", state, {"left": bud, "right": bud, "case": {"open": False, "charging": False}, "noise": "ambient"})

# In the open case: each with its own level, charging.
earbuds.apply(state, 0x8109, bytes((0, 2, 1, 0, 2, 1)))
earbuds.apply(state, 0x8106, bytes((0, 3, 1, 0x80 | 45, 2, 60, 3, 0x80 | 90)))
check("left", state["left"], {"place": "case", "level": 45, "charging": True})
check("right", state["right"], {"place": "out", "level": 60, "charging": False})
check("open case", (state["case"]["level"], state["case"]["charging"], state["case"]["open"]), (90, True, True))
check("case time", abs(state["case"]["at"] - time.time()) < 5, True)
# Closing the lid keeps the case's last reading.
earbuds.apply(state, 0x8106, bytes((0, 3, 1, 46, 2, 60, 3, 0)))
check("closed case", (state["case"]["level"], state["case"]["charging"], state["case"]["open"]), (90, False, False))

# Noise: each mode, and cancelling at the strength it last had.
check("default strength", earbuds.noise_payload({}, "cancel"), bytes((1, 1, 8)))
earbuds.apply(state, 0x810C, bytes((0, 1, 1, 0x10)))
check("cancel", (state["noise"], earbuds.noise_payload(state, "cancel")), ("cancel", bytes((1, 1, 0x10))))
check("off", earbuds.noise_payload(state, "off"), bytes((1, 1, 1)))
check("unknown mode", earbuds.noise_payload(state, "loud"), None)
check("error reply", earbuds.apply(state, 0x810C, bytes((1,))), False)
check("empty reply", earbuds.apply(state, 0x0204, b""), False)
for junk in (b"\xaa", b"\xaa\x03\x01\x02\x03", b"\xaa\xff" + b"\x00" * 20, os.urandom(400)):
    earbuds.split_frames(junk)

path = earbuds.memory_path("00:11:22:33:44:55")
check("nothing remembered", earbuds.recall(path), {})
earbuds.remember(path, state)
kept = earbuds.recall(path)
check("remembered", (sorted(kept), kept["case"]["level"], kept["case"]["charging"]), (["case", "strength"], 90, False))
path.write_text("[]")
check("damaged memory", earbuds.recall(path), {})
PY
[[ $(stat -c '%a' "$cache/island-shell" 2>/dev/null || true) == 700 \
    && $(stat -c '%a' "$cache/island-shell/earbuds" 2>/dev/null || true) == 700 ]] || {
    echo 'earbuds cache directory is not private'; exit 1;
}
echo "Earbud protocol tests: PASS"
