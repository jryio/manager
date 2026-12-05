#!/usr/bin/env bash
# check.sh — pre-commit gate: no secrets, shell scripts parse, every host
# evaluates. Read-only; safe to run as any user.
#
#   scripts/check.sh            all checks
#   scripts/check.sh --fast     skip the full-history secret scan
set -euo pipefail

repo=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$repo"

step() { printf '\n== %s\n' "$*"; }

step "secrets"
# Every secret belongs in 1Password (my.1password.com). Known false positives
# (placeholder tokens in vendored upstream docs) are allowlisted in .gitleaks.toml.
if [ "${1:-}" = "--fast" ]; then
  gitleaks dir --no-banner --redact .
else
  gitleaks git --no-banner --redact .
fi

step "shell syntax"
sh -n bootstrap/install.sh
for f in scripts/*.sh; do bash -n "$f"; done
if command -v shellcheck >/dev/null 2>&1; then
  shellcheck -S warning -s sh -e SC1007 bootstrap/install.sh
  shellcheck -S warning -e SC1007 scripts/audit.sh scripts/check.sh
fi
for f in modules/home-manager/shell/*.zsh; do zsh -n "$f"; done

step "evaluate every host"
for host in hosts/*/; do
  host=$(basename "$host")
  [ -f "hosts/$host/default.nix" ] || continue
  printf '%s: ' "$host"
  nix eval --raw "path:$repo#darwinConfigurations.$host.config.system.build.toplevel.drvPath" 2>/dev/null
  echo
done

echo
echo "all checks passed"
