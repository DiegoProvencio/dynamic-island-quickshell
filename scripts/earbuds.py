#!/usr/bin/env python3
"""What the earbuds know about themselves and BlueZ does not tell: the charge
of each bud and of the case, whether they are worn, and the noise mode.

    earbuds.py ADDRESS [NAME]

Speaks the vendor's protocol of OPPO, OnePlus and realme earbuds, as documented
by the Gadgetbridge project. Prints one JSON line per change until its stdin
closes or the link drops; "noise cancel|off|ambient" on stdin changes the mode.
Exits quietly (status 1) with any other earbuds.

The case only reports while its lid is open: that tells whether it is (`open`),
and its last reading is kept in $XDG_CACHE_HOME/island-shell/earbuds.
"""
import json
import os
import re
import select
import socket
import struct
import sys
import time
from pathlib import Path

SERVICE = bytes.fromhex("0000079ad10211e19b2300025b00a5a5")
BATTERY, WEAR, NOISE, SET_NOISE, CHANGED = 0x0106, 0x0109, 0x010C, 0x0404, 0x0204
REPLY = 0x8000
PLACES = {0: "case", 1: "out", 3: "ear"}
# The noise mode is a bit mask and its layout differs between brands; only
# realme's is known to be the same in all its models.
NOISE_BRANDS = ("realme",)                  # as in earbudBrands, qml/logic.js
NOISE_OFF, NOISE_AMBIENT = 0x01, 0x02
NOISE_CANCEL = (0x08, 0x10, 0x04, 0x20)     # strong, medium, light, adaptive


def frame(command, sequence, payload=b""):
    return struct.pack("<BBHHBH", 0xAA, 7 + len(payload), 0, command, sequence & 0xFF, len(payload)) + payload


def split_frames(data):
    """The (command, payload) frames in `data`, and the bytes left over."""
    frames = []
    while True:
        start = data.find(b"\xaa")
        if start < 0:
            return frames, b""
        data = data[start:]
        if len(data) < 2 or len(data) < 2 + data[1]:
            return frames, data
        body, rest = data[2:2 + data[1]], data[2 + data[1]:]
        if len(body) < 7 or struct.unpack("<H", body[5:7])[0] != len(body) - 7:
            data = data[1:]     # not a frame after all
            continue
        frames.append((struct.unpack("<H", body[2:4])[0], body[7:]))
        data = rest


def pairs(payload):
    """(index, value) entries of a battery or wear payload."""
    return [(payload[i], payload[i + 1]) for i in range(2, min(len(payload) - 1, 2 + 2 * payload[1]), 2)]


def apply(state, command, payload):
    """Updates `state` with a frame. Returns whether it said anything."""
    kind = command
    if command == CHANGED and payload:
        kind = {1: BATTERY | REPLY, 2: WEAR | REPLY}.get(payload[0])
    elif not payload or payload[0] != 0:
        return False            # an error reply
    if kind == BATTERY | REPLY and len(payload) >= 2:
        for index, value in pairs(payload):
            part = {1: "left", 2: "right", 3: "case"}.get(index)
            level = value & 0x7F
            # A closed case says 0: not empty, just out of reach.
            if part == "case" and level == 0:
                state[part] = dict(state.get(part) or {}, open=False, charging=False)
            elif part and level <= 100:
                state[part] = dict(state.get(part) or {}, level=level, charging=bool(value & 0x80))
                if part == "case":
                    state[part].update(at=int(time.time()), open=True)
        return True
    if kind == WEAR | REPLY and len(payload) >= 2:
        for index, value in pairs(payload):
            part = {1: "left", 2: "right"}.get(index)
            if part and value in PLACES:
                state[part] = dict(state.get(part) or {}, place=PLACES[value])
        return True
    if kind == NOISE | REPLY and len(payload) >= 4 and payload[1] == 1:
        mask = payload[3]
        if mask in NOISE_CANCEL:
            state["strength"] = mask
        state["noise"] = {NOISE_OFF: "off", NOISE_AMBIENT: "ambient"}.get(mask, "cancel" if mask in NOISE_CANCEL else "")
        return True
    return False


def noise_payload(state, mode):
    """Noise cancelling comes back at the strength it last had."""
    masks = {"off": NOISE_OFF, "ambient": NOISE_AMBIENT, "cancel": state.get("strength", NOISE_CANCEL[0])}
    return bytes((1, 1, masks[mode])) if mode in masks else None


def channel_in(record):
    """RFCOMM channel in an SDP attribute list, None without one."""
    match = re.search(rb"\x19\x00\x03\x08(.)", record, re.DOTALL)
    return match[1][0] if match else None


def find_channel(address):
    """Asks the earbuds (SDP) which channel their service is on."""
    with socket.socket(socket.AF_BLUETOOTH, socket.SOCK_SEQPACKET, socket.BTPROTO_L2CAP) as link:
        link.settimeout(4)
        link.connect((address, 1))
        record, more = b"", b"\0"
        for attempt in range(1, 9):
            query = b"\x35\x11\x1c" + SERVICE + b"\x02\x00" + b"\x35\x03\x09\x00\x04" + more
            link.send(struct.pack(">BHH", 6, attempt, len(query)) + query)
            reply = link.recv(4096)
            if len(reply) < 8 or reply[0] != 7:
                return None
            size = struct.unpack(">H", reply[5:7])[0]
            record, more = record + reply[7:7 + size], reply[7 + size:]
            if more[:1] in (b"", b"\0"):
                break
        return channel_in(record)


def connect(address):
    """The open link. Right after connecting the earbuds need a moment."""
    for wait in (0, 1, 2, 4):
        time.sleep(wait)
        try:
            channel = find_channel(address)
            if channel is None:
                return None
            link = socket.socket(socket.AF_BLUETOOTH, socket.SOCK_STREAM, socket.BTPROTO_RFCOMM)
            link.settimeout(4)
            link.connect((address, channel))
            return link
        except OSError:
            continue
    return None


def memory_path(address):
    cache = os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache"
    return Path(cache) / "island-shell" / "earbuds" / (address.replace(":", "") + ".json")


def recall(path):
    """The case and the noise strength as they were last seen."""
    try:
        saved = json.loads(path.read_text())
        state = {}
        case = saved.get("case")
        if isinstance(case, dict) and isinstance(case.get("level"), int) and isinstance(case.get("at"), int):
            state["case"] = {"level": case["level"], "charging": False, "at": case["at"]}
        if saved.get("strength") in NOISE_CANCEL:
            state["strength"] = saved["strength"]
        return state
    except (OSError, ValueError, AttributeError):
        return {}


def remember(path, state):
    kept = {key: state[key] for key in ("case", "strength") if key in state}
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        for private_dir in (path.parent.parent, path.parent):
            if private_dir.stat().st_uid == os.getuid():
                private_dir.chmod(0o700)
        partial = path.with_suffix(".tmp")
        partial.write_text(json.dumps(kept))
        partial.replace(path)
    except OSError:
        pass


def main(address, name=""):
    if not re.fullmatch(r"(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}", address) or not hasattr(socket, "AF_BLUETOOTH"):
        return 1
    link = connect(address)
    if link is None:
        return 1
    path, knows_noise = memory_path(address), name.lower().startswith(NOISE_BRANDS)
    state, sequence, pending, shown = recall(path), 0, b"", ""

    def send(command, payload=b""):
        nonlocal sequence
        link.sendall(frame(command, sequence, payload))
        sequence += 1

    with link:
        send(BATTERY)
        send(WEAR)
        if knows_noise:
            send(NOISE, b"\x01\x01")
        stdin = sys.stdin.buffer.raw
        while True:
            readable, _, _ = select.select([link, stdin], [], [])
            if stdin in readable:
                order = stdin.read(256)
                if not order:
                    return 0
                for line in order.decode(errors="replace").splitlines():
                    payload = noise_payload(state, line.removeprefix("noise ").strip())
                    if knows_noise and line.startswith("noise ") and payload:
                        send(SET_NOISE, payload)
                        # What they did, not what they were told.
                        send(NOISE, b"\x01\x01")
            if link in readable:
                data = link.recv(1024)
                if not data:
                    return 0
                frames, pending = split_frames(pending + data)
                # `apply` is called for every frame, in order.
                if any([apply(state, command, payload) for command, payload in frames]):
                    line = json.dumps({key: value for key, value in state.items() if key != "strength"})
                    if line != shown and ("level" in (state.get("left") or {}) or "level" in (state.get("right") or {})):
                        print(line, flush=True)
                        remember(path, state)
                        shown = line


if __name__ == "__main__":
    try:
        sys.exit(main(*sys.argv[1:3]))
    except (OSError, KeyboardInterrupt, TypeError):
        sys.exit(1)
