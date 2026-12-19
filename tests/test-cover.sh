#!/usr/bin/env bash
# cover.py against a server in 127.0.0.1, with the names resolved here: what it
# accepts, where it agrees to go, its limits and its folder. No network.
set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
mkdir -p "$tmp_dir/runtime"

# For TLS: a certificate that only these tests trust.
if command -v openssl >/dev/null 2>&1; then
    openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj /CN=cover.example \
        -addext 'subjectAltName=DNS:cover.example' \
        -addext 'keyUsage=critical,digitalSignature,keyCertSign' \
        -keyout "$tmp_dir/key.pem" -out "$tmp_dir/cert.pem" 2>/dev/null || rm -f "$tmp_dir/cert.pem"
fi

XDG_RUNTIME_DIR="$tmp_dir/runtime" XDG_CACHE_HOME="$tmp_dir/cache" COVER_ROOT="$root/scripts" \
    python3 -I - "$tmp_dir" <<'PY'
import hashlib
import http.server
import os
import signal
import socket
import socketserver
import ssl
import stat
import struct
import subprocess
import sys
import threading
import time

sys.dont_write_bytecode = True
sys.path.insert(0, os.environ["COVER_ROOT"])
import cover

SCRIPT = os.path.join(os.environ["COVER_ROOT"], "cover.py")
TMP = sys.argv[1]
FOLDER = os.path.join(os.environ["XDG_RUNTIME_DIR"], "island-shell", "covers")
failed = []


def check(label, got, want=True):
    if got != want:
        print(f"FAIL: {label}: got {got!r}, want {want!r}")
        failed.append(label)


def png(width=8, height=8, rest=b"rest"):
    return b"\x89PNG\r\n\x1a\n" + struct.pack(">I4sII", 13, b"IHDR", width, height) + b"\x08\x02\0\0\0" + rest


def jpeg(width, height):
    return (b"\xff\xd8\xff\xe0" + struct.pack(">H", 16) + b"JFIF" + bytes(10) + b"\xff\xff\xc2"
            + struct.pack(">HBHH", 11, 8, height, width) + bytes(16))


# ── A server ────────────────────────────────────────────────────────────────
PAGES = {
    "/ok.png": png(), "/a%20b.png": png(), "/q?a=1&b=2": png(),
    "/evil.svg": b'<svg xmlns="http://www.w3.org/2000/svg"/>', "/empty": b"",
    "/bomb.png": png(30000, 30000), "/big": png(rest=bytes(cover.MAX_BYTES)),
}
hits = []


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_GET(self):
        hits.append((self.path, self.headers["Host"]))
        try:
            self.answer()
        except OSError:
            pass   # The other side left, as it should.

    def answer(self):
        if self.path.startswith("/to?"):
            self.send_response(302)
            self.send_header("Location", self.path[4:])
            self.end_headers()
        elif self.path.startswith("/hops/"):
            left = int(self.path[6:])
            self.send_response(302)
            self.send_header("Location", f"/hops/{left - 1}" if left > 1 else "/ok.png")
            self.end_headers()
        elif self.path.startswith("/slow"):
            self.send_response(200)
            self.end_headers()
            time.sleep(0.6)
            self.wfile.write(png())
        elif self.path == "/drip":
            self.send_response(200)
            self.end_headers()
            self.wfile.write(png())
            while True:
                self.wfile.write(b".")
                time.sleep(0.1)
        elif self.path == "/endless":
            self.send_response(200)
            self.end_headers()
            self.wfile.write(png())
            while True:
                self.wfile.write(bytes(65536))
        elif self.path == "/short":
            self.send_response(200)
            self.send_header("Content-Length", "5000")
            self.end_headers()
            self.wfile.write(png())
        elif self.path in PAGES:
            self.send_response(200)
            self.send_header("Content-Length", str(len(PAGES[self.path])))
            self.end_headers()
            self.wfile.write(PAGES[self.path])
        else:
            self.send_error(404)


class Server(socketserver.ThreadingTCPServer):
    daemon_threads = True

    def handle_error(self, *_):
        pass   # A handshake refused on purpose.


def serve(context=None):
    server = Server(("127.0.0.1", 0), Handler)
    if context:
        server.socket = context.wrap_socket(server.socket, server_side=True, do_handshake_on_connect=False)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server.server_address[1]


PORT = serve()
BASE = f"http://127.0.0.1:{PORT}"


def run(*arguments):
    done = subprocess.run([sys.executable, "-I", SCRIPT, *arguments], stdout=subprocess.PIPE, timeout=20)
    return done.returncode, done.stdout.decode().rstrip("\n")


def kept(url):
    return os.path.join(FOLDER, hashlib.sha256(url.encode()).hexdigest())


def names():
    return sorted(name for name in os.listdir(FOLDER) if name != ".lock")


# ── The script as it is used ────────────────────────────────────────────────
url = BASE + "/ok.png"
check("a cover", run(url), (0, kept(url)))
with open(kept(url), "rb") as copy:
    check("its bytes", copy.read(), png())
check("private folder", stat.S_IMODE(os.stat(FOLDER).st_mode), 0o700)
check("private file", stat.S_IMODE(os.stat(kept(url)).st_mode), 0o600)
before = len(hits)
check("again, from the cache", run(url), (0, kept(url)))
check("without asking for it", len(hits), before)
check("spaces and a query", (run(BASE + "/a b.png")[0], run(BASE + "/q?a=1&b=2")[0]), (0, 0))

count = len(names())
for label, arguments in {
    "local network with --public": ("--public", BASE + "/new.png"),
    "SVG": (BASE + "/evil.svg",), "empty": (BASE + "/empty",), "not found": (BASE + "/none",),
    "too many pixels": (BASE + "/bomb.png",), "too large": (BASE + "/big",),
    "too large, not said": (BASE + "/endless",), "cut short": (BASE + "/short",),
    "five redirections": (BASE + "/hops/5",), "redirection to a file": (BASE + "/to?file:///etc/passwd",),
    "credentials": (f"http://user:secret@127.0.0.1:{PORT}/ok.png",), "empty credentials": (f"http://@127.0.0.1:{PORT}/ok.png",),
    "file": ("file:///etc/passwd",), "ftp": ("ftp://127.0.0.1/x",), "no host": ("http:///x",),
    "bad port": ("http://127.0.0.1:99999/x",), "bad address": ("http://[::1/x",), "nothing": (), "no address": ("",),
}.items():
    check(label, run(*arguments), (1, ""))
check("nothing kept of those", len(names()), count)
check("--public never asked", "/new.png" in [path for path, _ in hits], False)
check("four redirections", run(BASE + "/hops/4")[0], 0)

# Two at once: the second one waits and uses the copy of the first.
before = len(hits)
pair = [subprocess.Popen([sys.executable, "-I", SCRIPT, BASE + "/slow.png"], stdout=subprocess.PIPE) for _ in range(2)]
check("two at once", [(one.communicate()[0].decode().strip(), one.returncode) for one in pair],
      [(kept(BASE + "/slow.png"), 0)] * 2)
check("brought once", len(hits) - before, 1)

# Ended in the middle: at once, and nothing is left.
before = names()
script = subprocess.Popen([sys.executable, "-I", SCRIPT, BASE + "/drip"], stdout=subprocess.PIPE)
while "/drip" not in [path for path, _ in hits]:
    time.sleep(0.02)
started = time.monotonic()
script.send_signal(signal.SIGTERM)
check("ended prints nothing", script.communicate()[0], b"")
check("ended at once", time.monotonic() - started < 1)
check("ended leaves nothing", names(), before)

# The limit is for the whole run: for a server that drips and for a name that
# does not resolve.
for label, change in {"drip": "", "resolver": "cover.resolve = lambda *_: time.sleep(30)"}.items():
    code = ("import sys, time; sys.dont_write_bytecode = True; sys.path.insert(0, sys.argv[1]); import cover\n"
            f"cover.TOTAL = 0.7\n{change}\nsys.exit(cover.main([sys.argv[2]]))")
    started = time.monotonic()
    done = subprocess.run([sys.executable, "-I", "-c", code, os.environ["COVER_ROOT"], BASE + "/drip"],
                          stdout=subprocess.PIPE, timeout=20)
    check(f"{label}: time over", (done.returncode, done.stdout, time.monotonic() - started < 3), (1, b"", True))

# ── The folder ──────────────────────────────────────────────────────────────
for index in range(30):
    name = hashlib.sha256(str(index).encode()).hexdigest()
    with open(os.path.join(FOLDER, name), "wb") as old:
        old.write(png())
    os.utime(old.name, (1000 + index, 1000 + index))
for name, age in (("old.tmp", 600), ("new.tmp", 1)):
    open(os.path.join(FOLDER, name), "w").close()
    os.utime(os.path.join(FOLDER, name), (time.time() - age,) * 2)
url = BASE + "/to?/ok.png"
check("one more", run(url)[0], 0)
left = names()
check("only the last ones", len([name for name in left if len(name) == 64]), cover.KEPT)
check("the new one among them", os.path.basename(kept(url)) in left)
check("partial files", [name for name in left if name.endswith(".tmp")], ["new.tmp"])
os.unlink(os.path.join(FOLDER, "new.tmp"))

# A copy that is not one is brought again; a link is never followed.
victim = os.path.join(TMP, "victim")
with open(victim, "wb") as handle:
    handle.write(b"mine")
os.unlink(kept(url))
os.symlink(victim, kept(url))
check("link instead of a copy", (run(url)[0], os.path.islink(kept(url))), (0, False))
with open(victim, "rb") as handle:
    check("what it led to", handle.read(), b"mine")
os.rename(FOLDER, FOLDER + ".real")
os.symlink(FOLDER + ".real", FOLDER)
check("link instead of the folder", run(BASE + "/ok.png"), (1, ""))
os.unlink(FOLDER)
os.rename(FOLDER + ".real", FOLDER)

runtime = os.environ.pop("XDG_RUNTIME_DIR")
url = BASE + "/ok.png"
check("without a runtime directory", run(url),
      (0, os.path.join(os.environ["XDG_CACHE_HOME"], "island-shell", "covers", os.path.basename(kept(url)))))
os.environ["XDG_RUNTIME_DIR"] = runtime

# ── Where it goes ───────────────────────────────────────────────────────────
for address, public in {
    "93.184.216.34": True, "2606:2800:220:1::1": True, "::ffff:93.184.216.34": True, "64:ff9b::5db8:d822": True,
    "127.0.0.1": False, "0.0.0.0": False, "10.0.0.1": False, "172.16.0.1": False, "192.168.1.1": False,
    "169.254.169.254": False, "100.64.0.1": False, "224.0.0.1": False, "240.0.0.1": False, "255.255.255.255": False,
    "::": False, "::1": False, "fe80::1": False, "fe80::1%eth0": False, "fc00::1": False, "fec0::1": False,
    "ff02::1": False, "::ffff:127.0.0.1": False, "::ffff:192.168.1.1": False, "::127.0.0.1": False,
    "64:ff9b::7f00:1": False, "64:ff9b::c0a8:101": False, "2002:7f00:1::": False, "2002:5db8:d822::1": False,
}.items():
    check(f"is_public({address})", cover.is_public(address), public)

# Names are resolved here, and every connection ends in the server above.
NAMES = {
    "cover.example": ["93.184.216.34"], "other.example": ["93.184.216.35"], "home.example": ["192.168.1.5"],
    "mixed.example": ["93.184.216.34", "192.168.1.5"], "mapped.example": ["::ffff:10.0.0.1"],
    "down.example": ["93.184.216.99", "93.184.216.34"],
}
resolved, dialled = [], []
real_dial = cover.dial
target = PORT


def getaddrinfo(host, port, *_, **__):
    resolved.append(host)
    if host == "rebind.example":
        answers = ["93.184.216.34"] if resolved.count(host) == 1 else ["127.0.0.1"]
    else:
        answers = NAMES[host]
    return [(socket.AF_INET6 if ":" in one else socket.AF_INET, socket.SOCK_STREAM, 6, "", (one, port)) for one in answers]


def dial(family, address, timeout):
    dialled.append(address)
    if address[0] == "93.184.216.99":
        raise ConnectionRefusedError
    return real_dial(socket.AF_INET, ("127.0.0.1", target), timeout)


socket.getaddrinfo, cover.dial = getaddrinfo, dial


def fetch(url, public_only=False):
    resolved.clear(), dialled.clear(), hits.clear()
    try:
        return bytes(cover.fetch(url, public_only)) == png()
    except (OSError, ValueError):
        return False


check("public", fetch("http://cover.example/ok.png", True))
check("to the address checked", dialled, [("93.184.216.34", 80)])
check("with its name in Host", hits, [("/ok.png", "cover.example")])
check("another port in Host", (fetch("http://cover.example:81/ok.png"), hits), (True, [("/ok.png", "cover.example:81")]))
check("resolved once", (fetch("http://rebind.example/ok.png", True), resolved, dialled),
      (True, ["rebind.example"], [("93.184.216.34", 80)]))
check("the next address when one is down", fetch("http://down.example/ok.png", True))
for host in ("home", "mixed", "mapped"):
    check(f"{host} with --public", (fetch(f"http://{host}.example/ok.png", True), dialled), (False, []))
check("home", fetch("http://home.example/ok.png"))
check("home to home", fetch("http://home.example/to?http://home.example/ok.png"))
check("home to public", fetch("http://home.example/to?http://cover.example/ok.png"))
check("public to public", fetch("http://cover.example/to?http://other.example/ok.png", True))
for public_only in (False, True):
    check(f"public to home, {public_only}",
          (fetch("http://cover.example/to?http://home.example/ok.png", public_only), len(hits)), (False, 1))
check("home to public to home",
      (fetch("http://home.example/to?http://cover.example/to?http://home.example/ok.png"), len(hits)), (False, 2))

certificate = os.path.join(TMP, "cert.pem")
if os.path.exists(certificate):
    asked = []
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(certificate, os.path.join(TMP, "key.pem"))
    context.sni_callback = lambda _, name, __: asked.append(name)
    target = serve(context)
    check("TLS: unknown certificate", (fetch("https://cover.example/ok.png"), hits), (False, []))
    os.environ["SSL_CERT_FILE"] = certificate
    asked.clear()
    check("TLS", (fetch("https://cover.example/ok.png", True), asked, hits),
          (True, ["cover.example"], [("/ok.png", "cover.example")]))
    check("TLS: another name", (fetch("https://other.example/ok.png"), hits), (False, []))
else:
    print("Cover tests: TLS not tried, it needs openssl")

# ── What it is ──────────────────────────────────────────────────────────────
pad = bytes(30)
for label, data, size in (
    ("PNG", png(640, 480), (640, 480)),
    ("JPEG", jpeg(640, 480), (640, 480)),
    ("JPEG without a size", b"\xff\xd8\xff\xda" + pad, (0, 0)),
    ("GIF", b"GIF89a" + struct.pack("<HH", 640, 480) + pad, (640, 480)),
    ("BMP", b"BM" + bytes(12) + struct.pack("<Iii", 40, 640, -480) + pad, (640, 480)),
    ("old BMP", b"BM" + bytes(12) + struct.pack("<IHH", 12, 640, 480) + pad, (640, 480)),
    ("WebP", b"RIFF\0\0\0\0WEBPVP8 " + bytes(7) + b"\x9d\x01\x2a" + struct.pack("<HH", 640, 480) + pad, (640, 480)),
    ("lossless WebP", b"RIFF\0\0\0\0WEBPVP8L\0\0\0\0\x2f" + struct.pack("<I", 639 | 479 << 14) + pad, (640, 480)),
    ("extended WebP", b"RIFF\0\0\0\0WEBPVP8X" + bytes(8) + b"\x7f\x02\0\xdf\x01\0" + pad, (640, 480)),
    ("SVG", b"<svg/>" + pad, (0, 0)),
):
    check(label, cover.dimensions(data), size)

sys.exit(1 if failed else 0)
PY

printf 'Cover tests: PASS\n'
