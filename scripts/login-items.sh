#!/usr/bin/env bash
# login-items.sh — add the declared login items that are missing.
#
# Only adds; never removes an item you added by hand. Apps not installed yet
# are skipped, so re-run after the App Store / manual installs finish.
# Apps that register themselves (SMAppService helpers such as 1Password or
# Little Snitch) are not listed: they appear under Login Items & Extensions
# once launched.
#
#   scripts/login-items.sh          add missing items
#   scripts/login-items.sh --list   show declared vs present
set -euo pipefail

declared=(
  "/Applications/Alfred 5.app"
  "/Applications/Amphetamine.app"
  "/Applications/Anybox.app"
  "/Applications/BackgroundifierBuddy.app"
  "/Applications/Bartender 6.app"
  "/Applications/BetterDisplay.app"
  "/Applications/Claude.app"
  "/Applications/CleanShot X.app"
  "/Applications/CodexBar.app"
  "/Applications/Dropbox.app"
  "/Applications/Hex.app"
  "/Applications/Keybase.app"
  "/Applications/LM Studio.app"
  "/Applications/MacWhisper.app"
  "/Applications/Mullvad VPN.app"
  "/Applications/Notion Calendar.app"
  "/Applications/Notion.app"
  "/Applications/OpenIn.app"
  "/Applications/Parcel Classic.app"
  "/Applications/Raycast.app"
  "/Applications/Rectangle.app"
  "/Applications/Rocket.app"
  "/Applications/Shortery.app"
  "/Applications/Zulip.app"
)

present=$(osascript -e 'tell application "System Events" to get the path of every login item' 2>/dev/null | tr ',' '\n' | sed 's/^ *//')

for app in "${declared[@]}"; do
  if grep -qxF "$app" <<<"$present"; then
    [ "${1:-}" = "--list" ] && echo "present  $app"
    continue
  fi
  if [ ! -d "$app" ]; then
    echo "skip     $app (not installed)"
    continue
  fi
  if [ "${1:-}" = "--list" ]; then
    echo "missing  $app"
    continue
  fi
  osascript -e "tell application \"System Events\" to make login item at end with properties {path:\"$app\", hidden:true}" >/dev/null
  echo "added    $app"
done
