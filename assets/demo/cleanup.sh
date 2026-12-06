#!/bin/bash
# Stops what setup.sh started (the fake vite processes and the demo Claude session) and removes DEMO_DIR.
here="$(cd "$(dirname "$0")" && pwd)"
DEMO_DIR="${DEMO_DIR:-$HOME/Desktop/cart-shop}"
pkill -f "$here/bin/vite" 2>/dev/null
pkill -f "claude --model haiku --permission-mode default --allowedTools Bash.jest" 2>/dev/null
[ -f "$DEMO_DIR/.dont-fry-demo" ] && rm -rf "$DEMO_DIR"
exit 0
