#!/usr/bin/env bash
# test-fresh-vm.sh — prove ./install works on a clean Mac: clone a fresh
# macOS VM with Tart, copy HEAD in, run ./install unattended for a new host,
# then check what it produced. Leaves the host machine untouched.
#
#   scripts/test-fresh-vm.sh [image]
#     image  default ghcr.io/cirruslabs/macos-sequoia-base:latest (~25 GB once)
#
# Needs `tart` (github.com/cirruslabs/tart releases) and `sshpass`. The VM is
# deleted at the end unless KEEP_VM=1.
set -euo pipefail

repo=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
image=${1:-ghcr.io/cirruslabs/macos-sequoia-base:latest}
vm=manager-fresh-test
tart=${TART:-tart}
ssh_opts=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR
  -o PubkeyAuthentication=no -o PreferredAuthentications=password -o ServerAliveInterval=30)

"$tart" delete "$vm" 2>/dev/null || true
"$tart" clone "$image" "$vm"
"$tart" set "$vm" --disk-size 160 --cpu 8 --memory 16384
"$tart" run "$vm" --no-graphics >/dev/null 2>&1 &
cleanup() {
  "$tart" stop "$vm" >/dev/null 2>&1 || true
  [ "${KEEP_VM:-0}" = 1 ] || "$tart" delete "$vm" >/dev/null 2>&1 || true
}
trap cleanup EXIT

ip=$("$tart" ip "$vm" --wait 240)
vm_ssh() { sshpass -p admin ssh "${ssh_opts[@]}" "admin@$ip" "$@"; }
until vm_ssh true 2>/dev/null; do sleep 5; done

git -C "$repo" bundle create /tmp/manager-fresh-test.bundle HEAD
sshpass -p admin scp "${ssh_opts[@]}" /tmp/manager-fresh-test.bundle "admin@$ip:/tmp/manager.bundle"
# The Cirrus image ships an npm-global yarn that a real fresh Mac does not have.
vm_ssh 'rm -f /opt/homebrew/bin/yarn; rm -rf /opt/homebrew/lib/node_modules/yarn'
vm_ssh 'git clone -q /tmp/manager.bundle ~/manager'
vm_ssh 'cd ~/manager && time ./install --config-name FRESH < /dev/null'

vm_ssh 'zsh -l' <<'EOF'
export PATH=/run/current-system/sw/bin:/opt/homebrew/bin:$PATH
fail=0
check() { if eval "$2" >/dev/null 2>&1; then echo "PASS $1"; else echo "FAIL $1"; fail=1; fi; }
check "system activated"             '[ -e /run/current-system ]'
check "home-manager linked ~/.zshrc"  '[ -L ~/.zshrc ]'
check "no brew bundle failure marker" '[ ! -e ~/.local/state/manager/brew-bundle.failed ]'
check "hostname applied"              '[ "$(scutil --get LocalHostName)" = FRESH ]'
check "Spotlight shortcut released"   '[ "$(/usr/libexec/PlistBuddy -c "Print :AppleSymbolicHotKeys:64:enabled" ~/Library/Preferences/com.apple.symbolichotkeys.plist)" = false ]'
check "dock seeded"                   '[ -e ~/.local/state/manager/dock.seeded ]'
check "re-run is a no-op"             'cd ~/manager && ./install --config-name FRESH < /dev/null 2>&1 | grep -q "already the active system"'
exit $fail
EOF
