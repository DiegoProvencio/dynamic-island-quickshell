#!/usr/bin/env python3
"""Bring the cover at a web address and print the path of its local copy.

Usage: cover.py [--public] URL

Exits 1 without printing anything if there is no safe cover there. Any web
page can choose the address, so it is never given to an image decoder as is:
what comes back has to be a raster image of a sane size, and arrive soon.

A player may serve its covers from the local network (Jellyfin, Navidrome), so
the address itself can be there. With --public, for what a browser announces,
it cannot; and a public server can never redirect to the local network.

The copies live in $XDG_RUNTIME_DIR/island-shell/covers, or under
${XDG_CACHE_HOME:-~/.cache} without a runtime directory: the last KEPT ones.
"""

import fcntl
import hashlib
import http.client
import ipaddress
import os
import re
import signal
import socket
import ssl
import stat
import sys
import threading
import time
from urllib.parse import quote, urljoin, urlsplit

TOTAL = 8.0
# For each address of a name but the last: one that is down leaves time for the next.
CONNECT = 2.5
MAX_BYTES = 12 * 1024 * 1024
MAX_PIXELS = 40 * 1000 * 1000
MAX_REDIRECTS = 4
KEPT = 24
# A *.tmp this old was left by a killed run; no write takes this long.
TMP_TTL = 60

PORTS = {"http": 80, "https": 443}
HEADERS = {
    "User-Agent": "island-shell/1.0",
    "Accept": "image/png, image/jpeg, image/webp, image/gif, image/bmp",
}
NAT64 = ipaddress.ip_network("64:ff9b::/96")


class Refused(ValueError):
    pass


# ── Where it comes from ─────────────────────────────────────────────────────

def is_public(address):
    ip = ipaddress.ip_address(address)
    if ip.version == 6:
        if ip.ipv4_mapped or ip in NAT64:
            # It leads to the IPv4 address in its last 32 bits.
            ip = ipaddress.IPv4Address(int(ip) & 0xFFFFFFFF)
        elif ip.sixtofour or ip.teredo or ip.is_site_local:
            return False
    return ip.is_global and not ip.is_multicast and not ip.is_reserved


def resolve(host, port):
    return [(family, address) for family, _, _, _, address
            in socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)]


def dial(family, address, timeout):
    connection = socket.socket(family, socket.SOCK_STREAM)
    try:
        connection.settimeout(timeout)
        connection.connect(address)
        connection.settimeout(TOTAL)
    except OSError:
        connection.close()
        raise
    return connection


def connect(host, port, public_only):
    """A connection to the host, and whether its address is public."""
    addresses = resolve(host, port)
    if public_only and not all(is_public(address[0]) for _, address in addresses):
        raise Refused("not a public address")
    # To the very address just checked: resolving the name again could give
    # another one (DNS rebinding).
    for index, (family, address) in enumerate(addresses, 1):
        last = index == len(addresses)
        try:
            return dial(family, address, TOTAL if last else CONNECT), is_public(address[0])
        except OSError:
            if last:
                raise
    raise Refused("no address")


def ask(url, public_only):
    """The connection with the request sent, and whether it is to a public address.

    The proxies in the environment are ignored: one would resolve the name by
    itself, and the address checked here would not be the one it reaches.
    """
    parts = urlsplit(url)
    host = parts.hostname
    if parts.scheme not in PORTS or not host or "@" in parts.netloc:
        raise Refused("not a plain web address")
    if not host.isascii():
        host = host.encode("idna").decode()
    port = parts.port or PORTS[parts.scheme]
    target = quote(parts.path or "/", safe="%/:=&?~+!$,;'@()*[]")
    if parts.query:
        target += "?" + quote(parts.query, safe="%/:=&?~+!$,;'@()*[]")

    connection, public = connect(host, port, public_only)
    try:
        if parts.scheme == "https":
            context = ssl.create_default_context()
            connection = context.wrap_socket(connection, server_hostname=host)
            client = http.client.HTTPSConnection(host, port, context=context)
        else:
            client = http.client.HTTPConnection(host, port)
        # The name is still the one in Host; with a socket it does not connect.
        client.auto_open = 0
        client.sock = connection
        client.request("GET", target, headers=HEADERS)
    except BaseException:
        connection.close()
        raise
    return client, public


def fetch(url, public_only):
    """The bytes of the cover, or an exception."""
    for _ in range(MAX_REDIRECTS + 1):
        client, public = ask(url, public_only)
        try:
            response = client.getresponse()
            if response.status == 200:
                return read(response)
            location = response.headers.get("Location")
            if response.status not in (301, 302, 303, 307, 308) or not location:
                raise Refused("no cover there")
        finally:
            client.close()
        url = urljoin(url, location)
        public_only = public_only or public
    raise Refused("too many redirections")


def read(response):
    if (response.length or 0) > MAX_BYTES:
        raise Refused("too large")
    data = bytearray()
    while True:
        part = response.read(64 * 1024)
        if not part:
            break
        data += part
        if len(data) > MAX_BYTES:
            raise Refused("too large")
        if len(data) >= 12 and not kind(data):
            raise Refused("not a raster image")
    if response.length:
        raise Refused("cut short")
    width, height = dimensions(data)
    if not 0 < width * height <= MAX_PIXELS:
        raise Refused("too many pixels")
    return data


# ── What it is ──────────────────────────────────────────────────────────────

def kind(data):
    """Its format by its first 12 bytes, "" if it is not one of the accepted."""
    if data[:8] == b"\x89PNG\r\n\x1a\n":
        return "png"
    if data[:3] == b"\xff\xd8\xff":
        return "jpeg"
    if data[:6] in (b"GIF87a", b"GIF89a"):
        return "gif"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "webp"
    if data[:2] == b"BM":
        return "bmp"
    return ""


def dimensions(data):
    """Width and height as its header tells them, (0, 0) if it does not.

    A file of a few kB can ask for gigabytes once decoded.
    """
    def big(at, size=2):
        return int.from_bytes(data[at:at + size], "big")

    def little(at, size=2, signed=False):
        return int.from_bytes(data[at:at + size], "little", signed=signed)

    format = kind(data)
    if len(data) < 26:
        return 0, 0
    if format == "png" and data[12:16] == b"IHDR":
        return big(16, 4), big(20, 4)
    if format == "gif":
        return little(6), little(8)
    if format == "bmp":
        if little(14, 4) == 12:
            return little(18), little(20)
        return abs(little(18, 4, True)), abs(little(22, 4, True))
    if format == "webp":
        if data[12:16] == b"VP8X":
            return little(24, 3) + 1, little(27, 3) + 1
        if data[12:16] == b"VP8L" and data[20] == 0x2F:
            return (little(21, 4) & 0x3FFF) + 1, (little(21, 4) >> 14 & 0x3FFF) + 1
        if data[12:16] == b"VP8 " and data[23:26] == b"\x9d\x01\x2a":
            return little(26) & 0x3FFF, little(28) & 0x3FFF
    if format == "jpeg":
        at = 2
        while True:
            at = data.find(b"\xff", at)
            if at < 0 or at + 9 > len(data):
                break
            marker = data[at + 1]
            if marker == 0xFF:
                at += 1
            elif marker in (0x00, 0x01) or 0xD0 <= marker <= 0xD8:
                at += 2
            elif 0xC0 <= marker <= 0xCF and marker not in (0xC4, 0xC8, 0xCC):
                return big(at + 7), big(at + 5)
            elif marker in (0xD9, 0xDA):
                break
            else:
                at += 2 + big(at + 2)
    return 0, 0


# ── Where it is kept ────────────────────────────────────────────────────────

def open_folder():
    """The folder's path and a descriptor of it: ours, private and not a link."""
    base = os.environ.get("XDG_RUNTIME_DIR", "")
    if not os.path.isabs(base) or not os.path.isdir(base):
        base = os.environ.get("XDG_CACHE_HOME", "")
        if not os.path.isabs(base):
            base = os.path.expanduser("~/.cache")
        os.makedirs(base, 0o700, exist_ok=True)
    flags = os.O_RDONLY | os.O_DIRECTORY | os.O_CLOEXEC
    path = base
    folder = os.open(base, flags)
    for name in ("island-shell", "covers"):
        try:
            os.mkdir(name, 0o700, dir_fd=folder)
        except FileExistsError:
            pass
        inner = os.open(name, flags | os.O_NOFOLLOW, dir_fd=folder)
        os.close(folder)
        folder = inner
        path = os.path.join(path, name)
        if os.fstat(folder).st_uid != os.getuid():
            raise Refused("somebody else's folder")
    os.fchmod(folder, 0o700)
    return path, folder


def wait_turn(folder, name):
    """Waits for another run that is bringing this same cover.

    The colours and the picture are asked for at once. One file for all of
    them, a byte for each cover; it is let go when the process ends.
    """
    try:
        lock = os.open(".lock", os.O_RDWR | os.O_CREAT | os.O_NOFOLLOW | os.O_CLOEXEC, 0o600, dir_fd=folder)
        fcntl.lockf(lock, fcntl.LOCK_EX, 1, int(name[:15], 16))
    except OSError:
        pass   # No locks there: at worst it is brought twice.


def is_kept(folder, name):
    try:
        copy = os.open(name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC, dir_fd=folder)
    except OSError:
        return False
    try:
        known = os.fstat(copy)
        if not stat.S_ISREG(known.st_mode) or known.st_uid != os.getuid() or not kind(os.read(copy, 12)):
            return False
        os.utime(copy)
        return True
    finally:
        os.close(copy)


def keep(folder, name, data):
    partial = f".{name}.{os.urandom(4).hex()}.tmp"
    # Until here nothing is on disk, so a signal may end the run at any time;
    # from here to the end it waits.
    held = signal.pthread_sigmask(signal.SIG_BLOCK, (signal.SIGTERM, signal.SIGINT, signal.SIGHUP))
    try:
        try:
            copy = os.open(partial, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_CLOEXEC, 0o600, dir_fd=folder)
            with open(copy, "wb") as handle:
                handle.write(data)
            os.replace(partial, name, src_dir_fd=folder, dst_dir_fd=folder)
        except OSError:
            remove(folder, partial)
            raise
        prune(folder)
    finally:
        signal.pthread_sigmask(signal.SIG_SETMASK, held)


def remove(folder, name):
    try:
        os.unlink(name, dir_fd=folder)
    except OSError:
        pass


def prune(folder):
    covers = []
    for name in os.listdir(folder):
        try:
            changed = os.stat(name, dir_fd=folder, follow_symlinks=False).st_mtime
        except OSError:
            continue   # Another run took it away.
        if re.fullmatch(r"[0-9a-f]{64}", name):
            covers.append((changed, name))
        elif name.endswith(".tmp") and time.time() - changed > TMP_TTL:
            remove(folder, name)
    for _, name in sorted(covers, reverse=True)[KEPT:]:
        remove(folder, name)


def main(arguments):
    public_only = arguments[:1] == ["--public"]
    if len(arguments) != 1 + public_only:
        return 1
    url = arguments[-1]
    # The limit is for all of it: a timeout for each read would let a server
    # that drips go on for ever, and resolving a name has none.
    watchdog = threading.Timer(TOTAL, os._exit, (1,))
    watchdog.daemon = True
    watchdog.start()
    try:
        path, folder = open_folder()
        name = hashlib.sha256(os.fsencode(url)).hexdigest()
        if not is_kept(folder, name):
            wait_turn(folder, name)
            if not is_kept(folder, name):
                data = fetch(url, public_only)
                # Not in the middle of the write.
                watchdog.cancel()
                watchdog.join()
                keep(folder, name, data)
    except (OSError, ValueError, http.client.HTTPException):
        return 1
    sys.stdout.buffer.write(os.fsencode(os.path.join(path, name)) + b"\n")
    sys.stdout.buffer.flush()
    return 0


if __name__ == "__main__":
    signal.signal(signal.SIGINT, signal.SIG_DFL)
    sys.exit(main(sys.argv[1:]))
