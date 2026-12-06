#!/bin/bash
# Run by demo.tape (hidden): copies the demo project to DEMO_DIR, starts a fake Vite dev server (idle) and,
# after DEMO_BUILD_DELAY seconds, a fake `vite build` that is busy for DEMO_BUILD_SECONDS, then starts Claude.
# DEMO_DIR must be a folder Claude Code already trusts (or inside one), so no trust dialog shows.
here="$(cd "$(dirname "$0")" && pwd)"
DEMO_DIR="${DEMO_DIR:-$HOME/Desktop/cart-shop}"
mkdir -p "$DEMO_DIR" && cp -R "$here/project/." "$DEMO_DIR/" && : >"$DEMO_DIR/.dont-fry-demo"
export PATH="$here/bin:$PATH"
unset DFMP_CLAMPED # inherited when recorded from a Claude session: it would switch the demo's low priority off
(vite dev >/dev/null 2>&1 &)
(sleep "${DEMO_BUILD_DELAY:-12}"; vite build) >/dev/null 2>&1 &
cd "$DEMO_DIR" || exit 1
clear
# User settings are left out (status line, other plugins); only this plugin is turned on. Only the fake jest
# is allowed without a prompt: the recording never approves a prompt.
exec claude --model haiku --permission-mode default --allowedTools 'Bash(jest:*)' 'Bash(ls:*)' 'Bash(tail:*)' \
  --setting-sources project,local --settings '{"enabledPlugins":{"dont-fry-my-pc@dont-fry-my-pc":true}}'
