# shellcheck shell=bash
# Sourced by the line throttle.sh puts in Claude Code's env file, so it runs before every Bash command
# Claude runs, in that command's own shell (zsh or bash). $1: that shell, $2: this folder, $3: the session's
# state path. A heavy command (match.awk) is re-run at low priority by clamp-run.sh, in the same process.
# Never prints, sets no variables, and on any failure falls through: the command then runs unchanged.
if [ -n "$ZSH_EXECUTION_STRING$BASH_EXECUTION_STRING" ]; then
  [ -e "$3.ok" ] || { : >"$3.ok"; } 2>/dev/null # tells throttle.sh the route works
  if [ -n "$1" ] && [ -x /bin/sh ] && [ -r "$2/clamp-run.sh" ] &&
    DFMP_CMD="$ZSH_EXECUTION_STRING$BASH_EXECUTION_STRING" command awk -f "$2/match.awk" \
      "$HOME/.claude/dont-fry-my-pc/patterns.conf" "$2/../patterns.conf" >/dev/null 2>&1; then
    DFMP_CLAMPED=1 exec /bin/sh "$2/clamp-run.sh" "$1" "$ZSH_EXECUTION_STRING$BASH_EXECUTION_STRING" "$3"
  fi
fi
true
