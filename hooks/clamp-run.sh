#!/bin/sh
# Re-runs Claude Code's Bash shell command at low priority, in the same process (exec), so the exit code,
# the working directory Claude tracks, and Claude's timeout and stop all still apply.
# $1: the shell, $2: its -c string, $3: the session's state path. Any tool missing or failing: run the command
# unchanged. <state>.strong holds the text of the heavy command the ask under strain was about. The first heavy
# command run after it removes it (allowed, or the next one after a No) and runs in background mode only if it
# contains that text, quotes and backslashes ignored (Claude Code wraps it as eval '<command>'). Else: utility.
# shortcut: without jq the marker holds the raw hook JSON and never matches, so no background mode.
DFMP_CLAMPED=1 && export DFMP_CLAMPED # the re-run shell skips clamp.sh
bg=""
if [ -e "$3.strong" ]; then
  want="$(tr -d "'\"\\\\" <"$3.strong" 2>/dev/null)" && rm -f "$3.strong" 2>/dev/null
  case "$(printf '%s' "$2" | tr -d "'\"\\\\" 2>/dev/null)" in *"$want"*) [ -n "$want" ] && bg=1 ;; esac
fi
if command -v taskpolicy >/dev/null 2>&1; then
  # macOS: utility keeps other apps responsive at no cost; -b (efficiency cores only) is 4 to 8 times slower.
  if [ -n "$bg" ]; then
    taskpolicy -b /bin/sh -c : 2>/dev/null && exec taskpolicy -b "$1" -c "$2"
  else
    taskpolicy -c utility /bin/sh -c : 2>/dev/null && exec taskpolicy -c utility "$1" -c "$2"
  fi
fi
# Linux: SCHED_IDLE runs only when the CPU is otherwise idle; nice is the fallback.
command -v chrt >/dev/null 2>&1 && chrt -i 0 /bin/sh -c : 2>/dev/null && exec chrt -i 0 "$1" -c "$2"
command -v nice >/dev/null 2>&1 && nice -n 19 /bin/sh -c : 2>/dev/null && exec nice -n 19 "$1" -c "$2"
exec "$1" -c "$2"
