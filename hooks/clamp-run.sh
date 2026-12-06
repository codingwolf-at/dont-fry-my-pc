#!/bin/sh
# Re-runs Claude Code's Bash shell command at low priority, in the same process (exec), so the exit code,
# the working directory Claude tracks, and Claude's timeout and stop all still apply.
# $1: the shell, $2: its -c string, $3: the session's state path (.strong: the user allowed a heavy command
# under strain, so use background mode). Any tool missing or failing: run the command unchanged.
DFMP_CLAMPED=1 && export DFMP_CLAMPED # the re-run shell skips clamp.sh
if command -v taskpolicy >/dev/null 2>&1; then
  # macOS: utility keeps other apps responsive at no cost; -b (efficiency cores only) is 4 to 8 times slower.
  if [ -e "$3.strong" ]; then
    taskpolicy -b /bin/sh -c : 2>/dev/null && exec taskpolicy -b "$1" -c "$2"
  else
    taskpolicy -c utility /bin/sh -c : 2>/dev/null && exec taskpolicy -c utility "$1" -c "$2"
  fi
fi
# Linux: SCHED_IDLE runs only when the CPU is otherwise idle; nice is the fallback.
command -v chrt >/dev/null 2>&1 && chrt -i 0 /bin/sh -c : 2>/dev/null && exec chrt -i 0 "$1" -c "$2"
command -v nice >/dev/null 2>&1 && nice -n 19 /bin/sh -c : 2>/dev/null && exec nice -n 19 "$1" -c "$2"
exec "$1" -c "$2"
