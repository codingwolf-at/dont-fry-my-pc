#!/bin/bash
# PreToolUse(Bash): before a heavy iOS/Android command, ask the user if the other platform
# is still running or the Mac reports throttling. Never denies; silent otherwise.
here="$(cd "$(dirname "$0")" && pwd)"
. "$here/lib.sh"

input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)" || cmd=""
[ -n "$cmd" ] || cmd="$input" # no jq: match the raw JSON

patterns="$HOME/.claude/dont-fry-my-pc/patterns.conf"
[ -f "$patterns" ] || patterns="$here/../patterns.conf"

platform=""
while read -r kind regex; do
  case "$kind" in ios | android) ;; *) continue ;; esac
  if printf '%s' "$cmd" | grep -Eq -- "$regex"; then platform="$kind" && break; fi
done <"$patterns"
[ -n "$platform" ] || exit 0

if [ "$platform" = ios ]; then
  busy="$(android_heavy; ios_heavy | grep xcodebuild)"
else
  busy="$(ios_heavy)"
fi

reason=""
[ -n "$busy" ] && reason="dont-fry-my-pc: already running: $(echo "$busy" | join). Shut it down first, or allow this to run both."
is_hot && reason="${reason:+$reason }dont-fry-my-pc: the Mac reports thermal or performance throttling. Consider waiting before this $platform build."
[ -n "$reason" ] || exit 0

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "$reason"
