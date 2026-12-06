#!/bin/bash
# Mode slow: heavy commands run at low priority, through Claude Code's env file (see clamp.sh).
#   throttle.sh start  (SessionStart): add one line to the env file that sources clamp.sh.
#   throttle.sh check  (PostToolUse Bash): if a command ran without clamp.sh, the route is broken.
# Either way a broken route is told to the user once per session. Modes slow and ask also get the worker caps line.
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=hooks/lib.sh
. "$here/lib.sh"
# Modes slow and ask, at start: one more env file line that caps the workers of tools that read an environment
# variable (README, "Worker caps"). A value the user set wins (${X:-N}). Turbo only below its default of 10.
if [ "$1" = start ] && [ "$mode" != rules ] && [ -n "$CLAUDE_ENV_FILE" ] && n="$(budget)" && [ -n "$n" ]; then
  # shellcheck disable=SC2016 # the ${...} expand in the Bash shell, not here
  caps="$(printf 'export CARGO_BUILD_JOBS="${CARGO_BUILD_JOBS:-%s}" RUST_TEST_THREADS="${RUST_TEST_THREADS:-%s}" PYTEST_XDIST_AUTO_NUM_WORKERS="${PYTEST_XDIST_AUTO_NUM_WORKERS:-%s}"' "$n" "$n" "$n")"
  # shellcheck disable=SC2016
  [ "$n" -lt 10 ] && caps="$caps"' TURBO_CONCURRENCY="${TURBO_CONCURRENCY:-'"$n"'}"'
  grep -qxF "$caps" "$CLAUDE_ENV_FILE" 2>/dev/null || printf '%s\n' "$caps" >>"$CLAUDE_ENV_FILE" 2>/dev/null
fi
[ "$mode" = slow ] || { cat >/dev/null; exit 0; }
input="$(cat)"
st="$(state throttle "$input")"
[ -e "$st.ok" ] && exit 0 # the route works
mkdir -p "${st%/*}" 2>/dev/null
find "${st%/*}" -name 'throttle-*' -mtime +7 -exec rm -f {} + 2>/dev/null # ended sessions

tell() { # why: one line to the user, once per session
  [ -e "$st.told" ] && return
  : >"$st.told" 2>/dev/null
  printf '{"systemMessage":"%s"}\n' "$(json_str "dont-fry-my-pc: $1, so heavy commands run at normal priority. Set mode to ask to be asked before them instead.")"
}
q() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; } # single-quote for the shell

case "$1" in
  start)
    [ -n "$CLAUDE_ENV_FILE" ] || { tell "Claude Code gave the plugin no env file"; exit 0; }
    grep -qF "$here/clamp.sh" "$CLAUDE_ENV_FILE" 2>/dev/null && exit 0 # resume, clear, compact: already there
    # shellcheck disable=SC2016 # $DFMP_CLAMPED and $0 expand in the Bash shell, not here
    printf 'if [ -z "$DFMP_CLAMPED" ] && [ -r %s ]; then . %s "$0" %s %s; fi\n' \
      "$(q "$here/clamp.sh")" "$(q "$here/clamp.sh")" "$(q "$here")" "$(q "$st")" >>"$CLAUDE_ENV_FILE" 2>/dev/null ||
      tell "the plugin could not write Claude Code's env file"
    ;;
  check) tell "low priority is not being applied (Claude Code's Bash shell did not run the plugin's env file line)" ;;
esac
exit 0
