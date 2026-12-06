#!/bin/bash
# PreToolUse(Agent|Task): before a subagent starts, ask the user if the machine is under strain.
# Modes slow and ask; silent otherwise. Does not count or limit subagents.
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=hooks/lib.sh
. "$here/lib.sh"
cat >/dev/null # drain stdin: no broken pipe for the caller
[ "$mode" = rules ] && exit 0
why="$(strain)" || exit 0
printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"%s"}}\n' \
  "$(json_str "dont-fry-my-pc: the machine is under strain ($why). A subagent adds more work; consider waiting before starting it.")"
