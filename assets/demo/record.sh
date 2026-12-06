#!/bin/bash
# Records assets/demo.gif: runs demo.tape (vhs, ttyd, ffmpeg), stops the demo processes, then crops the
# Claude Code header (it shows the account's plan) and converts to an optimised GIF. Run from anywhere.
set -u
cd "$(dirname "$0")/../.." || exit 1
vhs assets/demo/demo.tape; status=$?
bash assets/demo/cleanup.sh
[ "$status" -eq 0 ] && [ -f assets/demo/raw.mp4 ] || { echo "vhs failed ($status), no GIF made" >&2; exit 1; }
crop="${DEMO_CROP_TOP:-125}" # px: the 3-line header (it shows the plan), at Height 770 nothing scrolls
ffmpeg -loglevel error -y -i assets/demo/raw.mp4 -vf \
  "crop=iw:ih-$crop:0:$crop,fps=10,split[a][b];[a]palettegen=max_colors=64:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" \
  assets/demo.gif
rm -f assets/demo/raw.mp4
ls -l assets/demo.gif
