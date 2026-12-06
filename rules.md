# dont-fry-my-pc: the user installed this plugin to keep the load on this machine low

Treat these as hard rules for the whole session.

## core
- Run one heavy thing at a time: don't start a build, container, emulator or long test run while another is still going. Finish one, verify, shut it down, then start the next.
- Shut down dev servers, containers and other heavy processes as soon as verification is done. Only shut down what you started.
- Prefer incremental builds and reloads over full rebuilds. Don't clear caches unless needed.
- Before a long build, say so. If the machine is under strain (hot, loaded or short of memory), ask whether to wait.
## mobile
- Never run an iOS build, an Android build, a simulator and an emulator together. Do one platform, verify, shut it down, then the other.
- Batch device checks. Don't build or boot a simulator or emulator after every small change. Finish the change with static checks, call it "built, not run", and note what to check on which platform. Run the checks together when the user asks, or propose a run when the list gets long.
- Shut down simulators, emulators, Metro and Gradle/Kotlin daemons (`./gradlew --stop`) as soon as verification is done.
- Prefer JS reloads over full native rebuilds or `prebuild --clean`. Don't clear DerivedData unless needed.
## strict
- Avoid parallel subagents/workflows and wide repo scans when a targeted read will do.
- Run tsc/lint/format once at the end, not after every edit.
