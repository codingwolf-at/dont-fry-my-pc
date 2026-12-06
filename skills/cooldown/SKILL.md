---
name: cooldown
description: Show what is straining this machine right now (throttling, CPU load, memory pressure, running simulators, emulators, Gradle/Kotlin daemons, dev servers, builds) and shut down what the user picks. Use when the user says "cool down", "my Mac is hot", "what's heating my machine", "what's running", "shut everything down", "kill the simulators" or "free up memory".
---

# Cool down

1. Run `bash "${CLAUDE_PLUGIN_ROOT}/skills/cooldown/status.sh"`. It prints the strain state and a numbered list of heavy things running, each with its group and PIDs. It stops nothing.
2. If it prints "Running: nothing heavy", tell the user that and the strain line, and stop.
3. Otherwise show the user the list and ask which to stop. Stop nothing until they answer, even if they already said "shut everything down". For each item marked "build in progress", warn that stopping it loses the build.
4. Stop only what they chose, the gentle way, and tell them each command you ran:
   - iOS Simulator: `xcrun simctl shutdown all` (shuts down every booted simulator).
   - Android emulator: `adb emu kill`. With more than one emulator, find its serial with `adb devices` and run `adb -s <serial> emu kill`.
   - Gradle daemon: `./gradlew --stop` in the Android project (`android/` in React Native or Expo), or `gradle --stop`. It stops only daemons of that Gradle version; for one still running, `kill -TERM <pid>`.
   - Kotlin daemon: usually exits with the Gradle daemon; if still running, `kill -TERM <pid>`.
   - Builds, dev servers and anything else: `kill -INT <pid>` (same as Ctrl-C). If it is still running a few seconds later (`kill -0 <pid>`), `kill -TERM <pid>`. For a Rust compile, signal its parent `cargo` (`ps -o ppid= -p <pid>`) so it does not start the next crate.
   - Never `kill -9` on your own. If something survives SIGTERM, say so; use `kill -9 <pid>` only if the user then asks for it.
5. Run the script again and report what is still running and the strain line.
