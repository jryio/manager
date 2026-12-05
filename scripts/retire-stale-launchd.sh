#!/usr/bin/env bash
# retire-stale-launchd.sh — retire launchd jobs whose executable no longer
# exists (the app or Homebrew prefix that installed them is gone). Such a job
# can never start, so removing it cannot break anything; it only stops login
# noise and Background Items clutter.
#
#   scripts/retire-stale-launchd.sh            list what would be retired
#   scripts/retire-stale-launchd.sh --apply    retire the user's agents
#   sudo scripts/retire-stale-launchd.sh --apply   also /Library agents+daemons
#
# Retired plists move to ~/.local/state/manager/retired-launchd/ (or
# /var/db/manager/retired-launchd/ as root) instead of being deleted.
set -euo pipefail

apply=0
[ "${1:-}" = "--apply" ] && apply=1

if [ "$(id -u)" -eq 0 ]; then
  dirs="/Library/LaunchAgents /Library/LaunchDaemons"
  backup=/var/db/manager/retired-launchd
else
  dirs="$HOME/Library/LaunchAgents"
  backup=${XDG_STATE_HOME:-$HOME/.local/state}/manager/retired-launchd
fi

program_of() {
  /usr/libexec/PlistBuddy -c 'Print :Program' "$1" 2>/dev/null ||
    /usr/libexec/PlistBuddy -c 'Print :ProgramArguments:0' "$1" 2>/dev/null || true
}

found=0
for dir in $dirs; do
  for plist in "$dir"/*.plist; do
    [ -e "$plist" ] || continue
    program=$(program_of "$plist")
    case "$program" in /*) ;; *) continue ;; esac # relative names resolve via PATH
    [ -e "$program" ] && continue
    found=1
    label=$(/usr/libexec/PlistBuddy -c 'Print :Label' "$plist" 2>/dev/null || basename "$plist" .plist)
    echo "stale: $label ($program missing)"
    [ "$apply" -eq 1 ] || continue
    mkdir -p "$backup"
    if [ "$dir" = /Library/LaunchDaemons ]; then
      launchctl bootout "system/$label" 2>/dev/null || true
    elif [ "$(id -u)" -ne 0 ]; then
      launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
    fi
    mv "$plist" "$backup/"
  done
done

[ "$found" -eq 1 ] || echo "no stale launchd jobs"
[ "$apply" -eq 1 ] || [ "$found" -eq 0 ] || echo "re-run with --apply to retire them (backups kept)"
