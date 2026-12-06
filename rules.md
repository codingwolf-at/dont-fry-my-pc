# dont-fry-my-pc: the user installed this plugin to keep the load on this machine low

Treat these as hard rules for the whole session.

## core
- Test only what you changed (the touched test files or packages), not the whole suite. Run the full suite once, at the end or when the user asks.
- Scope typecheck, lint and build to the changed packages with the task runner's filter or affected option. Never the whole repository after a small change.
- One heavy command at a time: no parallel heavy tool calls, no heavy commands spread over subagents.
- No watch modes or dev servers unless the user asked. Shut down what you started, and only that, once you are done with it.
- Merges and rebases: resolve conflicts in batches. Take one side for lockfiles and generated files and regenerate them once at the end. No full typecheck or test run between batches.
- Search narrowly. Don't scan the whole repository or read generated, vendored or dependency trees.
- Prefer incremental builds. Don't clear caches unless needed.
- Heavy commands may run at low priority, so slower: run long ones in the background or with a longer timeout.
- A command refused or held with a reason starting `dont-fry-my-pc:` means the machine is busy or strained: wait or do something light, and tell the user. Don't retry it in a loop or reword it to get around the hook.
- Say so before starting anything long.
## mobile
- Never run an iOS build, an Android build, a simulator and an emulator together. One platform at a time; shut it down before the next.
- Batch device checks: after a change, run static checks, call it "built, not run" and note what to check on which platform. Run the checks together when the user asks, or propose a run when the list gets long.
- Shut down simulators, emulators, Metro and Gradle/Kotlin daemons (`./gradlew --stop`) once verification is done.
- Prefer JS reloads over native rebuilds or `prebuild --clean`. Don't clear DerivedData unless needed.
## strict
- No subagents for work this session can do, and never several at once.
- Run typecheck, lint and format once at the end, not after edits.
- Run the full test suite only when the user asks.
- Read only the files the task needs; no exploring for context.
