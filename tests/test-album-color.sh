#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
unset XDG_CONFIG_HOME ISLAND_COLORS_CSS
mkdir -p "$tmp_dir/bin" "$tmp_dir/home/.config/waybar" "$tmp_dir/runtime"
printf '@define-color primary #123456;\n' > "$tmp_dir/home/.config/waybar/colors.css"

cat > "$tmp_dir/bin/magick" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$MOCK_MAGICK_LOG"
[[ "${MAGICK_CONFIGURE_PATH:-}" == */imagemagick ]] || { printf 'NO_POLICY'; exit 0; }
for argument in "$@"; do
    case "$argument" in
        png:*/island-shell/covers/*'[0]') printf '1,2,3'; exit 0 ;;
        png:*'[0]'|jpeg:*'[0]') printf '300,44,5'; exit 0 ;;
    esac
done
printf 'UNFORCED_DECODER'
MOCK

# The web, in 127.0.0.1: it writes down what it is asked for. cover.py itself
# has its own tests (test-cover.sh).
requests="$tmp_dir/requests.log"
: > "$requests"
python3 -I - "$tmp_dir/port" "$requests" <<'PY' &
import http.server
import os
import socketserver
import sys
import time

COVER = b"\x89PNG\r\n\x1a\n\0\0\0\rIHDR\0\0\0\x08\0\0\0\x08\x08\x02\0\0\0mock"


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *_):
        pass

    def do_GET(self):
        with open(sys.argv[2], "a") as log:
            log.write(self.path + "\n")
        body = b"<svg/>" if self.path.endswith(".svg") else COVER
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.path == "/slow.png":
            time.sleep(5)
        self.wfile.write(body)


class Server(socketserver.ThreadingTCPServer):
    daemon_threads = True

    def handle_error(self, *_):
        pass


with Server(("127.0.0.1", 0), Handler) as server:
    with open(sys.argv[1] + ".new", "w") as port:
        port.write(str(server.server_address[1]))
    os.rename(sys.argv[1] + ".new", sys.argv[1])
    server.serve_forever()
PY
server_pid=$!
trap 'kill "$server_pid" 2>/dev/null; rm -rf "$tmp_dir"' EXIT
for (( tries = 0; tries < 100; tries++ )); do
    [[ ! -e "$tmp_dir/port" ]] || break
    sleep 0.05
done
web="127.0.0.1:$(< "$tmp_dir/port")"

chmod +x "$tmp_dir/bin/magick"
export PATH="$tmp_dir/bin:$PATH"
export HOME="$tmp_dir/home"
export XDG_RUNTIME_DIR="$tmp_dir/runtime"
export MOCK_MAGICK_LOG="$tmp_dir/magick.log"
: > "$MOCK_MAGICK_LOG"

assert_equal() {
    local expected=$1 actual=$2 context=$3
    if [[ "$expected" != "$actual" ]]; then
        printf 'FAIL: %s\nexpected: <%s>\nactual:   <%s>\n' "$context" "$expected" "$actual" >&2
        exit 1
    fi
}

printf '\x89PNG\r\n\x1a\nmock' > "$tmp_dir/sample art.png"
local_color=$("$project_dir/scripts/album-color.sh" "$tmp_dir/sample art.png")
assert_equal '#ff2c05' "$local_color" 'local sample is parsed and clamped'

fallback=$("$project_dir/scripts/album-color.sh" 'file://attacker.invalid/etc/passwd')
assert_equal '#123456' "$fallback" 'non-local file URLs are rejected'

for (( run = 0; run < 2; run++ )); do
    remote_color=$("$project_dir/scripts/album-color.sh" "http://$web/cover.png")
    assert_equal '#010203' "$remote_color" 'safe remote artwork is sampled'
done
assert_equal '/cover.png' "$(< "$requests")" 'a remote cover is downloaded once'

# Non-raster "covers" (SVG/MVG scripts) never reach ImageMagick.
printf 'push graphic-context\nimage over 0,0 0,0 "ephemeral:/etc/passwd"\n' > "$tmp_dir/evil.png"
printf '<svg xmlns="http://www.w3.org/2000/svg"/>' > "$tmp_dir/evil.svg"
before_magick=$(wc -l < "$MOCK_MAGICK_LOG")
assert_equal '#123456' "$("$project_dir/scripts/album-color.sh" "$tmp_dir/evil.png")" 'MVG disguised as PNG is rejected'
assert_equal '#123456' "$("$project_dir/scripts/album-color.sh" "file://$tmp_dir/evil.svg")" 'SVG cover is rejected'
assert_equal '#123456' "$("$project_dir/scripts/album-color.sh" "http://$web/evil.svg")" 'remote SVG cover is rejected'
assert_equal "$before_magick" "$(wc -l < "$MOCK_MAGICK_LOG")" 'rejected covers are never passed to ImageMagick'

before=$(wc -l < "$requests")
credential_url=$("$project_dir/scripts/album-color.sh" "http://user:secret@$web/cover.png")
assert_equal '#123456' "$credential_url" 'credential-bearing artwork URL is rejected'
status=0; palette=$(ALBUM_COLOR_FALLBACK_STATUS=3 "$project_dir/scripts/album-color.sh" --public "http://$web/other.png") || status=$?
assert_equal '3 #123456' "$status $palette" 'a browser cannot send it to the local network'
assert_equal "$before" "$(wc -l < "$requests")" 'rejected URLs are never asked for'

# Killing the script mid-download (shell reload) ends it promptly, with nothing
# half done in the runtime dir.
"$project_dir/scripts/album-color.sh" "http://$web/slow.png" >/dev/null &
script_pid=$!
for (( tries = 0; tries < 100; tries++ )); do
    ! grep -q '/slow.png' "$requests" || break
    sleep 0.05
done
started=$(date +%s)
kill -TERM "$script_pid"
wait "$script_pid" 2>/dev/null || true
(( $(date +%s) - started < 3 )) || { echo 'FAIL: TERM did not stop the script promptly' >&2; exit 1; }
[[ -z "$(find "$XDG_RUNTIME_DIR" -name '*.tmp')" ]] || { echo 'FAIL: interrupted download left a temp file' >&2; exit 1; }

# Fallback exit status: 0 by default, as asked for otherwise. matugen-palette.sh
# exits 3 when its palette comes from the theme colour, so it is not cached.
status=0; "$project_dir/scripts/album-color.sh" 'file://attacker.invalid/x' >/dev/null || status=$?
assert_equal 0 "$status" 'fallback exits 0 by default'
status=0; ALBUM_COLOR_FALLBACK_STATUS=3 "$project_dir/scripts/album-color.sh" '' >/dev/null || status=$?
assert_equal 3 "$status" 'empty cover reports the fallback when asked'
status=0; ALBUM_COLOR_FALLBACK_STATUS=3 "$project_dir/scripts/album-color.sh" "$tmp_dir/sample art.png" >/dev/null || status=$?
assert_equal 0 "$status" 'a sampled cover is not a fallback'

cat > "$tmp_dir/bin/matugen" <<'MOCK'
#!/usr/bin/env bash
printf '{"source":"%s"}\n' "$3"
exit "${MOCK_MATUGEN_STATUS:-0}"
MOCK
chmod +x "$tmp_dir/bin/matugen"
status=0; palette=$("$project_dir/scripts/matugen-palette.sh" "$tmp_dir/sample art.png") || status=$?
assert_equal '0 {"source":"#ff2c05"}' "$status $palette" 'cover palette exits 0'
status=0; palette=$("$project_dir/scripts/matugen-palette.sh" 'file://attacker.invalid/x') || status=$?
assert_equal '3 {"source":"#123456"}' "$status $palette" 'theme-colour palette exits 3'
status=0; MOCK_MATUGEN_STATUS=5 "$project_dir/scripts/matugen-palette.sh" "$tmp_dir/sample art.png" >/dev/null || status=$?
assert_equal 5 "$status" 'a matugen failure is passed on'
status=0; palette=$("$project_dir/scripts/matugen-palette.sh" "http://$web/cover.png") || status=$?
assert_equal '0 {"source":"#010203"}' "$status $palette" 'remote cover palette exits 0'
status=0; palette=$("$project_dir/scripts/matugen-palette.sh" --public "http://$web/other.png") || status=$?
assert_equal '3 {"source":"#123456"}' "$status $palette" '--public is passed on'

printf 'Artwork color safety tests: PASS\n'
