#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp_dir=$(mktemp -d)
trap 'rm -rf "$tmp_dir"' EXIT
mkdir -p "$tmp_dir/bin" "$tmp_dir/home/.config/waybar" "$tmp_dir/runtime"
printf '@define-color primary #123456;\n' > "$tmp_dir/home/.config/waybar/colors.css"

cat > "$tmp_dir/bin/magick" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
for argument in "$@"; do
    [[ "$argument" != '-[0]' ]] || { cat >/dev/null; printf '1,2,3'; exit 0; }
done
printf '300,44,5'
MOCK

cat > "$tmp_dir/bin/curl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$MOCK_CURL_LOG"
printf 'mock image payload'
MOCK
chmod +x "$tmp_dir/bin/magick" "$tmp_dir/bin/curl"
export PATH="$tmp_dir/bin:$PATH"
export HOME="$tmp_dir/home"
export XDG_RUNTIME_DIR="$tmp_dir/runtime"
export MOCK_CURL_LOG="$tmp_dir/curl.log"

assert_equal() {
    local expected=$1 actual=$2 context=$3
    if [[ "$expected" != "$actual" ]]; then
        printf 'FAIL: %s\nexpected: <%s>\nactual:   <%s>\n' "$context" "$expected" "$actual" >&2
        exit 1
    fi
}

touch "$tmp_dir/sample art.png"
local_color=$("$project_dir/album-color.sh" "$tmp_dir/sample art.png")
assert_equal '#ff2c05' "$local_color" 'local sample is parsed and clamped'

fallback=$("$project_dir/album-color.sh" 'file://attacker.invalid/etc/passwd')
assert_equal '#123456' "$fallback" 'non-local file URLs are rejected'

remote_color=$("$project_dir/album-color.sh" 'https://music.example/cover.png')
assert_equal '#010203' "$remote_color" 'safe remote artwork is sampled'
grep -q -- '--proto =http,https --proto-redir =http,https -- https://music.example/cover.png' "$MOCK_CURL_LOG"

before=$(wc -l < "$MOCK_CURL_LOG")
credential_url=$("$project_dir/album-color.sh" 'https://user:secret@music.example/cover.png')
assert_equal '#123456' "$credential_url" 'credential-bearing artwork URL is rejected'
after=$(wc -l < "$MOCK_CURL_LOG")
assert_equal "$before" "$after" 'rejected URL is never passed to curl'

printf 'Artwork color safety tests: PASS\n'
