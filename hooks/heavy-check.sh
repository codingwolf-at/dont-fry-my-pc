#!/bin/bash
# PreToolUse(Bash): before a heavy command, ask the user if the machine is under strain, or if another heavy
# job is busy (mode slow: a busy `job` line of any group; mode ask, as in 0.2.0: another group's proc or job,
# or a job of its own group, busy or not). Setting ask_when_busy off drops the second. Never denies.
# In mode slow, an allowed command under strain runs in background mode: the .strong file, holding this command's
# text, tells clamp-run.sh (a hook cannot see the user's answer, so the clamp matches the command it runs).
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=hooks/lib.sh
. "$here/lib.sh"
[ "$mode" = rules ] && { cat >/dev/null; exit 0; } # drain stdin: no broken pipe for the caller

input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)" || cmd=""
[ -n "$cmd" ] || cmd="$input" # no jq: match the raw JSON
group="$(DFMP_CMD="$cmd" awk -f "$here/match.awk" "$conf")" || exit 0

busy="" next="Wait for it to finish, or allow this to run both."
if ! off "$CLAUDE_PLUGIN_OPTION_ASK_WHEN_BUSY"; then
  if [ "$mode" = ask ]; then busy="$(running "$group")" next="Shut it down first, or allow this to run both."; else busy="$(busy)"; fi
fi

reason=""
[ -n "$busy" ] && reason="dont-fry-my-pc: already running: $(echo "$busy" | join). $next"
if why="$(strain)"; then
  if [ -n "$reason" ]; then reason="$reason The"; else reason="dont-fry-my-pc: the"; fi # prefix once
  reason="$reason machine is under strain ($why). Consider waiting before this $group command."
fi
if [ "$mode" = slow ]; then
  st="$(state throttle "$input")" strong="$st.strong"
  # Background mode needs the env file route: it works (.ok), or was set up (.started) and not reported broken (.told).
  if [ -n "$reason" ] && { [ -e "$st.ok" ] || { [ -e "$st.started" ] && [ ! -e "$st.told" ]; }; }; then
    reason="$reason If you allow it, it runs in background mode: much slower, but easier on the machine."
    { mkdir -p "${strong%/*}" && printf '%s' "$cmd" >"$strong"; } 2>/dev/null
  else
    rm -f "$strong" 2>/dev/null
  fi
fi
[ -n "$reason" ] || exit 0

printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' "$(json_str "$reason")"
