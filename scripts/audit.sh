#!/usr/bin/env bash
# audit.sh — read-only report of how this machine differs from the repo.
#
#   scripts/audit.sh [config-name]      (default: LocalHostName)
#
# Sections:
#   ledger   declared formulae/casks that no longer resolve, or are
#            deprecated/disabled upstream (disabled ones break a fresh
#            `brew bundle`, so this exits non-zero when any are found)
#   drift    installed-but-undeclared and declared-but-missing brews, casks,
#            and Mac App Store apps
#   apps     /Applications bundles no declared cask or MAS entry accounts for
#
# Never installs, uninstalls, or writes anything.
set -euo pipefail

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
config=${1:-$(scutil --get LocalHostName 2>/dev/null || hostname -s)}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

nix eval --json "$repo#darwinConfigurations.$config.config.homebrew" \
  --apply 'h: { brews = map (b: b.name) h.brews; casks = map (c: c.name) h.casks; taps = map (t: t.name) h.taps; mas = h.masApps; }' \
  2>/dev/null >"$tmp/declared.json"

short() { sed 's|.*/||'; }
jq -r '.brews[]' "$tmp/declared.json" | sort >"$tmp/brews"
jq -r '.casks[]' "$tmp/declared.json" | sort >"$tmp/casks"
jq -r '.mas | to_entries[] | "\(.value)\t\(.key)"' "$tmp/declared.json" | sort >"$tmp/mas"

status=0

if [ -e "$HOME/.local/state/manager/brew-bundle.failed" ]; then
  echo "!! the last activation's brew bundle failed; the missing entries are listed below"
  status=1
fi

echo "== ledger health"
xargs brew info --json=v2 <"$tmp/brews" 2>/dev/null \
  | jq -r '.formulae[] | select(.deprecated or .disabled) | "formula \(.full_name): \(if .disabled then "DISABLED" else "deprecated" end) (\(.disable_reason // .deprecation_reason // "no reason")) \(.deprecation_replacement_formula // .deprecation_replacement_cask // "")"' \
  | tee "$tmp/bad-brews"
xargs brew info --cask --json=v2 <"$tmp/casks" 2>/dev/null \
  | jq -r '.casks[] | select(.deprecated or .disabled) | "cask \(.full_token): \(if .disabled then "DISABLED" else "deprecated" end) (\(.disable_reason // .deprecation_reason // "no reason"))"' \
  | tee "$tmp/bad-casks"
# Check names against the published index, not `brew info`: an installed
# keg keeps answering `brew info` after its formula leaves homebrew-core.
brew formulae >"$tmp/available-brews"
brew casks >"$tmp/available-casks"
# Tap-qualified names resolve from the tap's checkout, which `brew formulae`
# does not always list.
grep -v / "$tmp/brews" | grep -vxF -f "$tmp/available-brews" | sed 's/^/formula does not resolve: /' | tee -a "$tmp/bad-brews" || true
grep -v / "$tmp/casks" | grep -vxF -f "$tmp/available-casks" | sed 's/^/cask does not resolve: /' | tee -a "$tmp/bad-casks" || true
for name in $(grep / "$tmp/brews"); do
  brew info --formula "$name" >/dev/null 2>&1 || echo "formula does not resolve: $name"
done | tee -a "$tmp/bad-brews"
for name in $(grep / "$tmp/casks"); do
  brew info --cask "$name" >/dev/null 2>&1 || echo "cask does not resolve: $name"
done | tee -a "$tmp/bad-casks"
if grep -q -e DISABLED -e "does not resolve" "$tmp/bad-brews" "$tmp/bad-casks"; then status=1; fi

nix_managed="btop gh git htop jj television tmux vale"
# Installed on purpose but not declared, because a fresh machine cannot or
# should not get them. Keep the reason next to each name.
# postgresql@14: disabled upstream; AVA's legacy cluster needs its binary.
# crush, freeze, pdf-oxide: their taps (charmbracelet, yfedoseev) no longer
# clone on current Homebrew (invalid formula files upstream, 2026-12).
retained="postgresql@14 crush freeze pdf-oxide"
# markedit: current cask requires macOS 26. alacritty (disabled),
# codex-app (discontinued) and the powershell cask (deleted; the formula
# provides pwsh) are dead upstream but still installed on AVA.
retained_casks="markedit alacritty codex-app powershell"
echo
echo "== drift: brew leaves not declared (Nix-managed tools excluded)"
short <"$tmp/brews" | sort >"$tmp/brews-short"
brew leaves --installed-on-request | short | sort \
  | comm -23 - "$tmp/brews-short" \
  | grep -vxF -f <(tr ' ' '\n' <<<"$nix_managed $retained") || true

echo
echo "== drift: declared formulae not installed"
brew list --formula -1 | sort >"$tmp/installed-brews"
comm -23 "$tmp/brews-short" "$tmp/installed-brews" || true

echo
echo "== drift: casks installed but not declared"
short <"$tmp/casks" | sort >"$tmp/casks-short"
brew list --cask -1 | sort | comm -23 - "$tmp/casks-short" \
  | grep -vxF -f <(tr ' ' '\n' <<<"$retained_casks") || true

echo
echo "== drift: declared casks not installed"
brew list --cask -1 | sort | comm -13 - "$tmp/casks-short" || true

if command -v mas >/dev/null 2>&1; then
  mas list | awk '{print $1}' | sort >"$tmp/mas-installed"
  cut -f1 "$tmp/mas" | sort >"$tmp/mas-ids"
  echo
  echo "== drift: App Store apps installed but not declared"
  mas list | while read -r id rest; do
    grep -qx "$id" "$tmp/mas-ids" || echo "$id $rest"
  done
  echo
  echo "== drift: declared App Store apps not installed"
  while IFS=$'\t' read -r id name; do
    grep -qx "$id" "$tmp/mas-installed" || echo "$id $name"
  done <"$tmp/mas"
fi

echo
echo "== apps not accounted for by a cask or the App Store"
xargs brew info --cask --json=v2 <"$tmp/casks" 2>/dev/null \
  | jq -r '.casks[].artifacts[] | select(.app) | .app[] | strings' | sort -u >"$tmp/cask-apps"
for app in /Applications/*.app "$HOME"/Applications/*.app; do
  [ -e "$app" ] || continue
  [ -d "$app/Contents/_MASReceipt" ] && continue
  base=$(basename "$app")
  grep -qxF "$base" "$tmp/cask-apps" && continue
  echo "$app"
done

exit "$status"
