---
name: cooldown
description: Show what is straining this machine right now (throttling, CPU load, memory pressure, running simulators, emulators, Gradle/Kotlin daemons, dev servers, builds) and shut down what the user picks. Use when the user says "cool down", "my Mac is hot", "what's heating my machine", "what's running", "shut everything down", "kill the simulators" or "free up memory".
---

# Cool down

1. Run `bash "${CLAUDE_PLUGIN_ROOT}/skills/cooldown/status.sh"`. It prints the strain state, a numbered list of known heavy things running (group and PIDs), then "Busy now": whatever else uses the most CPU, with CPU, memory and PID. It stops nothing.
2. If it prints "Running: nothing heavy" and "Busy now: nothing else", tell the user that and the strain line, and stop.
3. Otherwise show the user the list and ask which numbers to stop. Stop nothing until they answer, even if they already said "shut everything down": that means the numbered items, never a "-" item. For each item marked "build in progress", warn that stopping it loses the build.
   - Lines starting with "-" are system processes, processes of root or another user, or Claude itself. Show them as information only. Never offer to stop them, and never stop them, even if asked: tell the user to use Activity Monitor (or their system monitor) themselves. This also holds for `kernel_task`, `WindowServer`, `launchd` or anything else that looks like part of the system, numbered or not, and for Claude Code or the Claude app, since stopping it ends this session.
   - "Busy now" can list the user's browser, editor or other apps. For an item marked "app, may hold unsaved work", and for any editor, browser or app on Linux, say it may hold unsaved work before stopping it.
4. Stop only what they chose, the gentle way, and tell them each command you ran:
   - iOS Simulator: `xcrun simctl shutdown all` (shuts down every booted simulator).
   - Android emulator: `adb emu kill`. With more than one emulator, find its serial with `adb devices` and run `adb -s <serial> emu kill`.
   - Gradle daemon: `./gradlew --stop` in the Android project (`android/` in React Native or Expo), or `gradle --stop`. It stops only daemons of that Gradle version; for one still running, `kill -TERM <pid>`.
   - Kotlin daemon: usually exits with the Gradle daemon; if still running, `kill -TERM <pid>`.
   - An app (marked "app"): quit it the normal way, so it can ask to save: `osascript -e 'quit app "<name>"'`. If it is still running, say so and let the user decide.
   - Builds, dev servers and anything else: `kill -INT <pid>` (same as Ctrl-C). If it is still running a few seconds later (`kill -0 <pid>`), `kill -TERM <pid>`. For a Rust compile, signal its parent `cargo` (`ps -o ppid= -p <pid>`) so it does not start the next crate.
   - Never `kill -9` on your own. If something survives SIGTERM, say so; use `kill -9 <pid>` only if the user then asks for it.
5. Run the script again and report what is still running and the strain line.
