# ink: pi coding agent on Inkling 2 Mini served by LM Studio.
# The LM Studio preset "Inkling Mini 2" owns sampling; it is bound to the model as its default
# preset, so API requests use it. INKLING_THINK=off|minimal|low|medium|high (default medium).
ink() {
  local lms="$HOME/.lmstudio/bin/lms"
  "$lms" server status >/dev/null 2>&1 || "$lms" server start >/dev/null || return 1
  if ! "$lms" ps 2>/dev/null | grep -q '^inkling-mini-2 '; then
    "$lms" load inkling-2-mini-uncensored --identifier inkling-mini-2 -c 131072 --gpu max -y >/dev/null || return 1
  fi
  pi --model "lmstudio/inkling-mini-2:${INKLING_THINK:-medium}" --no-skills \
    --append-system-prompt "$(cat "$HOME/.config/inkling/code-prompt.md")" "$@"
}
