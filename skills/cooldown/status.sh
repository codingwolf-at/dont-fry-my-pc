#!/bin/bash
# For /dont-fry-my-pc:cooldown: print the strain state and each heavy thing running now,
# with its group and PIDs, from the same patterns.conf the hooks use, then whatever else is
# using the most CPU right now. Stops nothing.
here="$(cd "$(dirname "$0")/../../hooks" && pwd)"
# shellcheck source=hooks/lib.sh
. "$here/lib.sh"

if why="$(strain)"; then echo "Strain: $why"; else echo "Strain: none, the machine is fine"; fi
n=0 matched=""
while read -r kind g rest; do
  case "$kind" in proc | job) ;; *) continue ;; esac
  pids="$(pgrep -f -- "${rest#* = }" 2>/dev/null | paste -sd' ' -)"
  [ -n "$pids" ] || continue
  [ $n = 0 ] && echo "Running:"
  n=$((n + 1))
  matched="$matched $pids"
  note=""
  [ "$kind" = job ] && note=", build in progress"
  echo "$n. ${rest%% = *} (group $g$note): PIDs $pids"
done <"$conf"
[ $n = 0 ] && echo "Running: nothing heavy"

# Hogs by CPU, whatever their name: one ps read. A process joins its parent's entry when both have
# the same name and owner (one line for a browser or a node tree). Processes listed above, and their
# children, are left out. Entries that must not be stopped get no number: system processes, anything
# not owned by this user, and Claude itself. Top 5 at BUSY_CPU (25%) or more.
tab="$(printf '\t')"
hogs="$(LC_ALL=C ps -A -ww -o pid= -o ppid= -o uid= -o pcpu= -o rss= -o args= 2>/dev/null | LC_ALL=C awk -v me="$(id -u)" -v m="$matched" -v min="$BUSY_CPU" '
  # Readable name: the app for anything inside X.app/Contents/, else the program, plus the script
  # for an interpreter (node vite.js). key: the name without the script, for grouping.
  function name(a, w, s, i, t) {
    if (match(a, /[^\/]+\.app\/Contents\//)) { key = substr(a, RSTART, RLENGTH - 14); return key }
    split(a, w, " "); s = w[1]; sub(/.*\//, "", s); key = s
    if (s ~ /^(node|nodejs|bun|deno|python[0-9.]*|ruby|perl|php)$/)
      for (i = 2; i in w; i++) if (w[i] !~ /^-/) { t = w[i]; sub(/.*\//, "", t); return s " " t }
    return s
  }
  BEGIN { split(m, x, " "); for (i in x) skip[x[i]] = 1 }
  {
    a = $0; sub(/^[ \t]*[0-9]+[ \t]+[0-9]+[ \t]+[0-9]+[ \t]+[0-9.]+[ \t]+[0-9]+[ \t]+/, "", a)
    p = $1; par[p] = $2; uid[p] = $3; cpu[p] = $4; rss[p] = $5; arg[p] = a; label[p] = name(a); k[p] = tolower(key)
  }
  END {
    for (p in par) {
      r = p; out = 0
      for (q = p; q in par && q != par[q] && d < 100; q = par[q]) { d++; if (q in skip) { out = 1; break } }
      d = 0
      if (out) continue
      while ((par[r] in par) && par[r] != r && k[par[r]] == k[r] && uid[par[r]] == uid[r]) r = par[r]
      sum[r] += cpu[p]; mem[r] += rss[p]; cnt[r]++
    }
    for (r in sum) {
      if (sum[r] < min || k[r] == "sysmond") continue # sysmond: busy because ps itself just asked it
      note = ""; ok = 1
      if (uid[r] != me || arg[r] ~ /^\/(System|usr\/libexec|usr\/sbin|sbin|usr\/lib\/systemd)\// || k[r] ~ /^(kernel_task|launchd|windowserver|systemd|xorg|xwayland|gnome-shell|plasmashell|kwin_x11|kwin_wayland|pipewire|pulseaudio)$/) { note = " (system, do not stop)"; ok = 0 }
      else if (k[r] == "claude" || arg[r] ~ /@anthropic-ai\/claude-code\//) { note = " (Claude itself, do not stop)"; ok = 0 }
      else if (arg[r] ~ /\.app\/Contents\//) note = " (app, may hold unsaved work)"
      mb = mem[r] / 1024; size = mb >= 1024 ? sprintf("%.1f GB", mb / 1024) : sprintf("%d MB", mb)
      more = cnt[r] > 1 ? sprintf(" (%d processes)", cnt[r]) : ""
      printf "%d\t%d\t%s%s: %d%% CPU, %s, PID %s%s\n", sum[r] + 0.5, ok, label[r], note, sum[r] + 0.5, size, r, more
    }
  }' | sort -t "$tab" -k1,1nr | head -n 5)"
if [ -z "$hogs" ]; then echo "Busy now: nothing else at ${BUSY_CPU}% CPU or more"; exit 0; fi
echo "Busy now (not in patterns.conf, ${BUSY_CPU}% CPU or more; - means do not stop):"
while IFS="$tab" read -r _ ok line; do
  if [ "$ok" = 1 ]; then n=$((n + 1)) && echo "$n. $line"; else echo "- $line"; fi
done <<EOF
$hogs
EOF
exit 0
