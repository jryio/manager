#!/usr/bin/env bash
# Opt-in, per-user Intel or Apple Silicon install. Never run inside activation or sudo.
set -euo pipefail
[[ $(uname -s) == Darwin && $(uname -m) =~ ^(arm64|x86_64)$ && $EUID != 0 && $(stat -f %u /dev/console) == "$EUID" ]] ||
  { echo 'Run from the signed-in Mac desktop on Intel or Apple Silicon.' >&2; exit 1; }
umask 077
version=4.11.1
base="https://github.com/openclaw/Peekaboo/releases/download/v$version"
app="$HOME/Applications/Peekaboo.app"
prefix="$HOME/.local/opt/peekaboo-$version"
cli="$HOME/.local/bin/peekaboo"
mkdir -p "$HOME/Applications" "$HOME/.local/opt" "$HOME/.local/bin"
verify_release() {
  local file=$1
  codesign --verify --deep --strict --check-notarization -R='anchor apple generic and certificate leaf[subject.OU] = "FWJYW4S8P8"' "$file"
}
if [[ ! -e $app && ! -e $prefix && ! -e $cli && ! -L $cli ]]; then
  stage=$(mktemp -d "$HOME/Applications/.peekaboo.XXXXXXXX")
  trap 'python3 -c "import shutil,sys; shutil.rmtree(sys.argv[1])" "$stage"' EXIT
  (
    cd "$stage"
    curl -fsSL --retry 2 "$base/Peekaboo-$version.app.zip" -o app.zip
    curl -fsSL --retry 2 "$base/peekaboo-macos-universal.tar.gz" -o cli.tar.gz
    shasum -a 256 -c - <<'SUMS'
01bb2b6c7ecec784c146a7b832f24549235c6aa05397e1e24205b882add697ee  app.zip
12dcda62c5120eaabef1343e52ce5f0491110c5eaf759b7b58bb88bcb8883517  cli.tar.gz
SUMS
    ditto -xk app.zip .
    tar xzf cli.tar.gz
    verify_release Peekaboo.app
    verify_release peekaboo-macos-universal/peekaboo
    spctl -a -t exec Peekaboo.app
    mv peekaboo-macos-universal "$prefix"
    mv Peekaboo.app "$app"
    ln -s "$prefix/peekaboo" "$cli"
  )
fi
[[ -d $app && -x $cli && $cli -ef $prefix/peekaboo ]] ||
  { echo 'Conflicting or partial installation. Inspect before retrying.' >&2; exit 1; }
verify_release "$app"
verify_release "$cli"
[[ $(defaults read "$app/Contents/Info.plist" CFBundleShortVersionString) == "$version" ]] ||
  { echo 'App version differs from pin. Review the upgrade first.' >&2; exit 1; }
"$cli" --version
open "$app"
echo 'Grant Peekaboo access in its onboarding window. Reopen it if prompted.'
