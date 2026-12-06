#!/bin/bash
# For /dont-fry-my-pc:cooldown: print the strain state and each heavy thing running now,
# with its group and PIDs, from the same patterns.conf the hooks use. Stops nothing.
here="$(cd "$(dirname "$0")/../../hooks" && pwd)"
# shellcheck source=hooks/lib.sh
. "$here/lib.sh"

if why="$(strain)"; then echo "Strain: $why"; else echo "Strain: none, the machine is fine"; fi
n=0
while read -r kind g rest; do
  case "$kind" in proc | job) ;; *) continue ;; esac
  pids="$(pgrep -f -- "${rest#* = }" 2>/dev/null | paste -sd' ' -)"
  [ -n "$pids" ] || continue
  [ $n = 0 ] && echo "Running:"
  n=$((n + 1))
  note=""
  [ "$kind" = job ] && note=", build in progress"
  echo "$n. ${rest%% = *} (group $g$note): PIDs $pids"
done <"$conf"
[ $n = 0 ] && echo "Running: nothing heavy"
exit 0
