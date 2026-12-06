# shellcheck shell=bash
# Shared checks for dont-fry-my-pc hooks. The caller sets $here to the hooks directory.
# pgrep only: cheap, and never starts a service (simctl would wake CoreSimulator).

# Strain thresholds (see strain below).
STRAIN_LOAD_PER_CORE=1.0 # 1-minute load average at or above this many per core
STRAIN_MEM_LEVEL=2       # macOS kern.memorystatus_vm_pressure_level: 1 normal, 2 warn, 4 critical
STRAIN_MEM_AVAIL_PCT=10  # Linux: MemAvailable below this percent of MemTotal
# Settings (userConfig in plugin.json) reach hooks as CLAUDE_PLUGIN_OPTION_<KEY>, only when set.
# A value that is not a plain non-negative number keeps the default above.
case "${CLAUDE_PLUGIN_OPTION_STRAIN_LOAD_PER_CORE:-x}" in .* | *. | *[!0-9.]* | *.*.*) ;; *) STRAIN_LOAD_PER_CORE="$CLAUDE_PLUGIN_OPTION_STRAIN_LOAD_PER_CORE" ;; esac
case "${CLAUDE_PLUGIN_OPTION_STRAIN_MEM_LEVEL:-x}" in *[!0-9]*) ;; *) STRAIN_MEM_LEVEL="$CLAUDE_PLUGIN_OPTION_STRAIN_MEM_LEVEL" ;; esac
case "${CLAUDE_PLUGIN_OPTION_STRAIN_MEM_AVAIL_PCT:-x}" in *[!0-9]*) ;; *) STRAIN_MEM_AVAIL_PCT="$CLAUDE_PLUGIN_OPTION_STRAIN_MEM_AVAIL_PCT" ;; esac
# off <value>: a switch is off only when set to false/0/off/no; unset or anything else is on.
off() { case "$1" in false | False | FALSE | 0 | off | no) return 0 ;; *) return 1 ;; esac; }
procfs="${DFMP_PROCFS:-/proc}" # the test points this at fake files
# mode: slow (default), ask or rules. 0.2.0's ask_prompt=false means rules while mode is unset.
case "$CLAUDE_PLUGIN_OPTION_MODE" in
  slow | ask | rules) mode="$CLAUDE_PLUGIN_OPTION_MODE" ;;
  *) mode=slow && off "$CLAUDE_PLUGIN_OPTION_ASK_PROMPT" && mode=rules ;;
esac

# budget: the worker cap for heavy tools from core_budget (half, the default, or quarter) and the online
# core count, rounded down, at least 1. Prints nothing for all, or when the core count is unknown.
budget() {
  local n d=2
  case "$CLAUDE_PLUGIN_OPTION_CORE_BUDGET" in all) return ;; quarter) d=4 ;; esac
  n="$(getconf _NPROCESSORS_ONLN 2>/dev/null)"
  case "$n" in '' | *[!0-9]*) return ;; esac
  n=$((n / d))
  [ "$n" -ge 1 ] || n=1
  echo "$n"
}

conf="$HOME/.claude/dont-fry-my-pc/patterns.conf"
# shellcheck disable=SC2154 # $here is set by the caller
[ -f "$conf" ] || conf="$here/../patterns.conf"

# running [group]: labels of running things from $conf, one per line.
# With a group: what a command of that group should wait for (other groups' proc and job
# lines, its own job lines). Without: everything, for the leftover report.
# shellcheck disable=SC2120 # the group argument is optional
running() {
  local kind g rest
  while read -r kind g rest; do
    case "$kind" in proc | job) ;; *) continue ;; esac
    if [ -n "$1" ]; then
      [ "$g" = - ] && continue
      [ "$g" = "$1" ] && [ "$kind" = proc ] && continue
    fi
    pgrep -f -- "${rest#* = }" >/dev/null 2>&1 && echo "${rest%% = *}"
  done <"$conf"
}

# strain: prints what strains the machine (throttling, high load, memory pressure) and
# succeeds, or prints nothing and fails. A missing tool or file counts as no strain.
strain() {
  local t l n m a
  if t="$(pmset -g therm 2>/dev/null)"; then
    if echo "$t" | grep -Eq 'CPU_Speed_Limit[[:space:]]*=[[:space:]]*[0-9]{1,2}$' ||
      echo "$t" | grep -i 'warning level' | grep -viq 'no .*warning level has been recorded'; then
      echo "thermal or performance throttling" && return 0
    fi
  fi
  if [ -r "$procfs/loadavg" ]; then read -r l _ <"$procfs/loadavg"; else l="$(sysctl -n vm.loadavg 2>/dev/null | awk '{print $2}')"; fi
  n="$(getconf _NPROCESSORS_ONLN 2>/dev/null)"
  if [ -n "$l" ] && [ -n "$n" ] && awk -v l="$l" -v n="$n" -v r="$STRAIN_LOAD_PER_CORE" 'BEGIN { exit !(n > 0 && l >= n * r) }'; then
    echo "high CPU load: $l on $n cores" && return 0
  fi
  if [ -r "$procfs/meminfo" ]; then
    a="$(awk '/^MemTotal:/ { t = $2 } /^MemAvailable:/ { a = $2 } END { if (t && a != "") print int(a * 100 / t) }' "$procfs/meminfo")"
    [ -n "$a" ] && [ "$a" -lt "$STRAIN_MEM_AVAIL_PCT" ] && echo "memory pressure: ${a}% available" && return 0
  else
    m="$(sysctl -n kern.memorystatus_vm_pressure_level 2>/dev/null)"
    case "$m" in '' | *[!0-9]*) ;; *) [ "$m" -ge "$STRAIN_MEM_LEVEL" ] && echo "memory pressure" && return 0 ;; esac
  fi
  return 1
}

# "a\nb" -> "a, b"
join() { paste -sd, - | sed 's/,/, /g'; }

# Escape text for a JSON string: labels and groups come from a file the user can edit.
json_str() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }

# state <name> <hook input>: path of this session's state file <name> in the plugin data folder.
# session_id is a UUID; keep only filename-safe characters. No id: one shared file.
state() {
  local sid
  sid="$(printf '%s' "$2" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([A-Za-z0-9_-]*\)".*/\1/p' | head -n 1)"
  printf '%s/%s-%s' "${CLAUDE_PLUGIN_DATA:-${TMPDIR:-/tmp}/dont-fry-my-pc}" "$1" "${sid:-shared}"
}
