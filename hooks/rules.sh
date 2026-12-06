#!/bin/bash
# SessionStart: print rules.md with only the rule sets picked in rule_sets ("## <set>" sections).
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=hooks/lib.sh
. "$here/lib.sh"
off "$CLAUDE_PLUGIN_OPTION_RULE_BLOCK" && exit 0
# Any separator works ("core mobile", "core, mobile"); unknown names are ignored.
sets=",$(printf '%s' "${CLAUDE_PLUGIN_OPTION_RULE_SETS:-core,mobile}" | tr 'A-Z' 'a-z' | tr -cs 'a-z' ','),"
SETS="$sets" awk '/^## / { s = $2; next } s == "" || index(ENVIRON["SETS"], "," s ",")' "$here/../rules.md"
# Tools capped only by a flag: Claude passes it (core_budget, see lib.sh).
n="$(budget)" && [ -n "$n" ] &&
  echo "- Worker cap on this machine is $n. Pass it yourself: jest and vitest \`--maxWorkers=$n\`, Gradle \`--max-workers=$n\`, \`go build\` and \`go test\` \`-p $n\`, xcodebuild \`-jobs $n\` and \`-maximum-parallel-testing-workers $n\`."
exit 0
