#!/bin/bash
# SessionStart: print rules.md with only the rule sets picked in rule_sets ("## <set>" sections).
here="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=hooks/lib.sh
. "$here/lib.sh"
off "$CLAUDE_PLUGIN_OPTION_RULE_BLOCK" && exit 0
# Any separator works ("core mobile", "core, mobile"); unknown names are ignored.
sets=",$(printf '%s' "${CLAUDE_PLUGIN_OPTION_RULE_SETS:-core,mobile}" | tr 'A-Z' 'a-z' | tr -cs 'a-z' ','),"
SETS="$sets" awk '/^## / { s = $2; next } s == "" || index(ENVIRON["SETS"], "," s ",")' "$here/../rules.md"
