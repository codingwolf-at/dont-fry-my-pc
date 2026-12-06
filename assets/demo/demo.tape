# Demo GIF for the README: a real Claude Code session with dont-fry-my-pc installed (the plugin must be
# installed at user scope). Re-record from the repository root with:  bash assets/demo/record.sh
# setup.sh starts a fake idle Vite dev server and a fake busy `vite build`, then Claude (haiku). The busy build
# makes the plugin ask before `jest`; the recording answers No (Escape), never Yes. Timings depend on how fast
# Claude answers: if the ask never shows or shows twice, re-run, or change DEMO_BUILD_DELAY/DEMO_BUILD_SECONDS.

Output assets/demo/raw.mp4

Set Shell "bash"
Set FontFamily "Menlo"
Set FontSize 16
Set Width 1000
Set Height 770
Set Padding 20
Set LineHeight 1.2
Set Theme "GitHub Dark"
Set TypingSpeed 70ms
Set Framerate 20

Hide
Type "bash assets/demo/setup.sh"
Enter
Sleep 9s
Show

Sleep 1s
Type "run the cart tests"
Sleep 500ms
Enter
Wait+Screen@40s /already running/
Sleep 7s
Down
Sleep 1s
Escape
Wait+Screen@10s /Interrupted/
Sleep 1500ms
Type "the build just finished, run them now"
Sleep 500ms
Enter
Wait+Screen@60s /Stop says/
Sleep 6s

Hide
Ctrl+C
Ctrl+C
Sleep 1s
