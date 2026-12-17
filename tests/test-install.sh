#!/usr/bin/env bash
set -euo pipefail

project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
tmp_dir=$(mktemp -d)
trap 'rm -rf -- "$tmp_dir"' EXIT
copy="$tmp_dir/island con acento á"
mkdir -p "$copy/tests" "$tmp_dir/bin" "$tmp_dir/home/.config/quickshell" "$tmp_dir/config"
cp "$project_dir/install.sh" "$copy/install.sh"
printf '#!/usr/bin/env bash\nexit 0\n' > "$copy/tests/doctor.sh"
chmod +x "$copy/tests/doctor.sh"
cat > "$tmp_dir/bin/qs" <<'MOCK'
#!/usr/bin/env bash
exit 0
MOCK
chmod +x "$tmp_dir/bin/qs"
export PATH="$tmp_dir/bin:$PATH" HOME="$tmp_dir/home" XDG_CONFIG_HOME="$tmp_dir/config"

output=$("$copy/install.sh")
[[ $output == *"qs -c island-shell"* ]] || { echo "install start line missing: $output"; exit 1; }
grep -q 'workspaceLabels' "$XDG_CONFIG_HOME/island-shell/config.json"
! grep -q 'use24h' "$XDG_CONFIG_HOME/island-shell/config.json"
"$copy/install.sh" >/dev/null

rm "$XDG_CONFIG_HOME/island-shell/config.json"
ln -s "$tmp_dir/missing" "$XDG_CONFIG_HOME/island-shell/config.json"
output=$("$copy/install.sh")
[[ -L $XDG_CONFIG_HOME/island-shell/config.json && $output == *"Settings already exist:"* ]] || {
    echo "broken settings symlink was not preserved: $output"; exit 1;
}

touch "$XDG_CONFIG_HOME/quickshell/shell.qml"
output=$("$copy/install.sh")
[[ $output == *"$XDG_CONFIG_HOME/quickshell/shell.qml hides"* \
    && $output == *"exec_cmd(\"qs -p $XDG_CONFIG_HOME/quickshell/island-shell\")"* \
    && $output == *"exec-once = qs -p"* ]] || {
    echo "custom Quickshell root warning missing: $output"; exit 1;
}
"$copy/install.sh" --uninstall >/dev/null
[[ ! -e $XDG_CONFIG_HOME/quickshell/island-shell && -L $XDG_CONFIG_HOME/island-shell/config.json ]] || {
    echo 'uninstall did not preserve user settings'; exit 1;
}
echo 'Install tests: PASS'
