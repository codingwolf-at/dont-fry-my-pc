#!/bin/bash
# Stop: tell the user which heavy processes are still running. Kills nothing.
# Reports a list once per session: silent while it stays the same, again when it changes.
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=hooks/lib.sh
. "$here/lib.sh"
off "$CLAUDE_PLUGIN_OPTION_LEFTOVER_REPORT" && { cat >/dev/null; exit 0; }
input="$(cat)"

left="$(running)"
state="$(state leftovers "$input")"
dir="${state%/*}"
if [ -z "$left" ]; then rm -f "$state" 2>/dev/null; exit 0; fi
[ "$left" = "$(cat "$state" 2>/dev/null)" ] && exit 0
{ mkdir -p "$dir" && printf '%s\n' "$left" >"$state"; } 2>/dev/null
# State of ended sessions: drop after a week.
find "$dir" -name 'leftovers-*' -mtime +7 -exec rm -f {} + 2>/dev/null

printf '{"systemMessage":"%s"}\n' "$(json_str "dont-fry-my-pc: still running: $(echo "$left" | join). Shut down what you no longer need.")"
