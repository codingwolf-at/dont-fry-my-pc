#!/bin/bash
# PreToolUse(Bash): before a heavy command, ask the user if the machine is under strain, and in mode ask
# also if another heavy group is still running. Never denies; silent otherwise.
# In mode slow, an allowed command under strain runs in background mode: the .strong file tells clamp-run.sh.
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=hooks/lib.sh
. "$here/lib.sh"
[ "$mode" = rules ] && { cat >/dev/null; exit 0; } # drain stdin: no broken pipe for the caller

input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)" || cmd=""
[ -n "$cmd" ] || cmd="$input" # no jq: match the raw JSON
group="$(DFMP_CMD="$cmd" awk -f "$here/match.awk" "$conf")" || exit 0

busy=""
[ "$mode" = ask ] && busy="$(running "$group")"

reason=""
[ -n "$busy" ] && reason="dont-fry-my-pc: already running: $(echo "$busy" | join). Shut it down first, or allow this to run both."
why="$(strain)" && reason="${reason:+$reason }dont-fry-my-pc: the machine is under strain ($why). Consider waiting before this $group command."
if [ "$mode" = slow ]; then
  strong="$(state throttle "$input").strong"
  if [ -n "$reason" ]; then
    reason="$reason If you allow it, it runs in background mode: much slower, but easier on the machine."
    { mkdir -p "${strong%/*}" && : >"$strong"; } 2>/dev/null
  else
    rm -f "$strong" 2>/dev/null
  fi
fi
[ -n "$reason" ] || exit 0

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "$(json_str "$reason")"
