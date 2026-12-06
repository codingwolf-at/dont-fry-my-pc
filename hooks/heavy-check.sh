#!/bin/bash
# PreToolUse(Bash): before a heavy command, ask the user if another heavy group is still
# running or the machine is under strain. Never denies; silent otherwise.
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=hooks/lib.sh
. "$here/lib.sh"
off "$CLAUDE_PLUGIN_OPTION_ASK_PROMPT" && { cat >/dev/null; exit 0; } # drain stdin: no broken pipe for the caller

input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)" || cmd=""
[ -n "$cmd" ] || cmd="$input" # no jq: match the raw JSON

group=""
while read -r kind g regex; do
  [ "$kind" = cmd ] || continue
  if printf '%s' "$cmd" | grep -Eq -- "$regex"; then group="$g" && break; fi
done <"$conf"
[ -n "$group" ] || exit 0

busy="$(running "$group")"

reason=""
[ -n "$busy" ] && reason="dont-fry-my-pc: already running: $(echo "$busy" | join). Shut it down first, or allow this to run both."
why="$(strain)" && reason="${reason:+$reason }dont-fry-my-pc: the machine is under strain ($why). Consider waiting before this $group command."
[ -n "$reason" ] || exit 0

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "$(json_str "$reason")"
