# dont-fry-my-pc: this machine overheats under sustained load

Treat these as hard rules for the whole session.

- Run one heavy thing at a time: never an iOS build, an Android build, a simulator and an emulator together. Do one platform, verify, shut it down, then the other.
- Batch device checks. Don't build or boot a simulator or emulator after every small change. Finish the change with static checks, call it "built, not run", and note what to check on which platform. Run the checks together when the user asks, or propose a run when the list gets long.
- Shut down simulators, emulators, Metro/dev servers and Gradle/Kotlin daemons (`./gradlew --stop`) as soon as verification is done. Only shut down what you started.
- Prefer incremental builds and JS reloads over full native rebuilds or `prebuild --clean`. Don't clear caches or DerivedData unless needed.
- Avoid parallel subagents/workflows and wide repo scans when a targeted read will do.
- Before a long build, say so. If the machine is already hot, ask whether to wait.
- Run tsc/lint/format once at the end, not after every edit.
