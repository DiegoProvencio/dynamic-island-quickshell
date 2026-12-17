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
        png:*cover-remote*'[0]') printf '1,2,3'; exit 0 ;;
        png:*'[0]'|jpeg:*'[0]') printf '300,44,5'; exit 0 ;;
    esac
done
printf 'UNFORCED_DECODER'
MOCK

cat > "$tmp_dir/bin/curl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$MOCK_CURL_LOG"
output=""
while [[ $# -gt 0 ]]; do [[ "$1" == -o ]] && { output=$2; shift; }; shift; done
printf '\x89PNG\r\n\x1a\nmock' > "$output"
[[ -z "${MOCK_CURL_SLEEP:-}" ]] || sleep "$MOCK_CURL_SLEEP"
MOCK
chmod +x "$tmp_dir/bin/magick" "$tmp_dir/bin/curl"
export PATH="$tmp_dir/bin:$PATH"
export HOME="$tmp_dir/home"
export XDG_RUNTIME_DIR="$tmp_dir/runtime"
export MOCK_CURL_LOG="$tmp_dir/curl.log"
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

remote_color=$("$project_dir/scripts/album-color.sh" 'https://music.example/cover.png')
assert_equal '#010203' "$remote_color" 'safe remote artwork is sampled'
grep -q -- '--proto =http,https --proto-redir =http,https -o .*cover-remote.* -- https://music.example/cover.png' "$MOCK_CURL_LOG"
[[ -z "$(ls "$XDG_RUNTIME_DIR" | grep cover-remote || true)" ]] || { echo 'FAIL: remote cover temp file left behind' >&2; exit 1; }

# Non-raster "covers" (SVG/MVG scripts) never reach ImageMagick.
printf 'push graphic-context\nimage over 0,0 0,0 "ephemeral:/etc/passwd"\n' > "$tmp_dir/evil.png"
printf '<svg xmlns="http://www.w3.org/2000/svg"/>' > "$tmp_dir/evil.svg"
before_magick=$(wc -l < "$MOCK_MAGICK_LOG")
assert_equal '#123456' "$("$project_dir/scripts/album-color.sh" "$tmp_dir/evil.png")" 'MVG disguised as PNG is rejected'
assert_equal '#123456' "$("$project_dir/scripts/album-color.sh" "file://$tmp_dir/evil.svg")" 'SVG cover is rejected'
assert_equal "$before_magick" "$(wc -l < "$MOCK_MAGICK_LOG")" 'rejected covers are never passed to ImageMagick'


before=$(wc -l < "$MOCK_CURL_LOG")
credential_url=$("$project_dir/scripts/album-color.sh" 'https://user:secret@music.example/cover.png')
assert_equal '#123456' "$credential_url" 'credential-bearing artwork URL is rejected'
after=$(wc -l < "$MOCK_CURL_LOG")
assert_equal "$before" "$after" 'rejected URL is never passed to curl'

# Killing the script mid-download (shell reload) removes the partial file
# promptly instead of waiting for curl or leaving it in the runtime dir.
MOCK_CURL_SLEEP=5 "$project_dir/scripts/album-color.sh" 'https://music.example/slow.png' >/dev/null &
script_pid=$!
sleep 0.5
started=$(date +%s)
kill -TERM "$script_pid"
wait "$script_pid" 2>/dev/null || true
(( $(date +%s) - started < 3 )) || { echo 'FAIL: TERM did not stop the download promptly' >&2; exit 1; }
[[ -z "$(ls "$XDG_RUNTIME_DIR" | grep cover-remote || true)" ]] || { echo 'FAIL: interrupted download left a temp file' >&2; exit 1; }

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

printf 'Artwork color safety tests: PASS\n'
