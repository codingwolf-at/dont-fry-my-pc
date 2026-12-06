#!/bin/bash
# Stop: tell the user which heavy processes are still running. Kills nothing.
here="$(cd "$(dirname "$0")" && pwd)"
. "$here/lib.sh"
cat >/dev/null

left="$(ios_heavy; android_heavy; dev_servers)"
[ -n "$left" ] || exit 0

printf '{"systemMessage":"dont-fry-my-pc: still running: %s. Shut down what you no longer need."}\n' "$(echo "$left" | join)"
