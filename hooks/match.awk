# Is a shell command heavy? Prints the group of the first `cmd` line in patterns.conf that matches a part
# of the command and succeeds; fails when none matches. The command text is in ENVIRON["DFMP_CMD"].
# Arguments: patterns.conf, and a fallback file used when the first does not exist.
# Parts that only print, list or search text (echo, cat, ls, grep, git, ...) or only set up the shell (., source,
# [, cd) are skipped, so `git commit -m "fix run:ios"` or `grep xcodebuild` are not heavy. So are help and version
# calls: a part with a word -h, --help or --version.
# Claude Code's Bash shell runs the command as `eval '<command>' < /dev/null`; when that shape is found, only
# the command itself is matched, not the shell setup around it.
# shortcut: splits on ; & | and newlines without parsing quotes, so a quoted separator can split a part wrongly.

# unquote(s): the first shell word of s with its quotes removed; sets `end` to the index just after it.
function unquote(s, out, c, i, n, q) {
  n = length(s); i = 1; out = ""
  while (i <= n) {
    c = substr(s, i, 1)
    if (c == "'") {
      q = index(substr(s, i + 1), "'"); if (!q) return ""
      out = out substr(s, i + 1, q - 1); i += q + 1
    } else if (c == "\"") {
      for (i++; i <= n && (c = substr(s, i, 1)) != "\""; i++) { if (c == "\\") c = substr(s, ++i, 1); out = out c }
      i++
    } else if (c == "\\") { out = out substr(s, i + 1, 1); i += 2 }
    else if (c == " " || c == "\t") break
    else { out = out c; i++ }
  }
  end = i
  return out
}

BEGIN {
  n = split("echo printf cat head tail less ls wc type grep egrep fgrep rg git gh man which command . source [ test cd", a, " ")
  for (i = 1; i <= n; i++) skip[a[i]] = 1
  n = split("if then else elif do while until time ! { ( eval", a, " ")
  for (i = 1; i <= n; i++) kw[a[i]] = 1

  f = ARGV[1]
  if ((r = (getline line < f)) < 0) { f = ARGV[2]; r = getline line < f }
  for (; r > 0; r = getline line < f) {
    if (!sub(/^[ \t]*cmd[ \t]+/, "", line)) continue
    g = line; sub(/[ \t].*/, "", g)
    if (!sub(/^[^ \t]+[ \t]+/, "", line)) continue
    sub(/[ \t]+$/, "", line)
    if (line != "") { k++; grp[k] = g; re[k] = line }
  }

  s = ENVIRON["DFMP_CMD"]
  for (t = s; (p = index(t, "eval ")) > 0; t = substr(t, p + 5)) {
    c = unquote(substr(t, p + 5))
    if (c != "" && substr(t, p + 5 + end - 1) ~ /^[ \t]*<[ \t]*\/dev\/null/) { s = c; break }
  }

  gsub(/[;&|]/, "\n", s)
  m = split(s, part, "\n")
  for (j = 1; j <= m; j++) {
    nw = split(part[j], w, " ")
    if (nw == 0) continue
    for (i = 1; i < nw; i++) { x = w[i]; sub(/^['"]+/, "", x); if (!(x in kw) && x !~ /^[A-Za-z_][A-Za-z0-9_]*=/) break }
    x = w[i]; sub(/^[({'"]+/, "", x); sub(/.*\//, "", x)
    if (x in skip || part[j] ~ /(^| )(-h|--help|--version)( |$)/) continue
    for (i = 1; i <= k; i++) if (part[j] ~ re[i]) { print grp[i]; exit 0 }
  }
  exit 1
}
