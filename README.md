# dont-fry-my-pc

A Claude Code plugin for Macs that overheat or run short on memory: fanless MacBook Airs, older Intel Macs,
8–16 GB laptops doing mobile work.

- **Rules at session start.** Claude gets a short rule block every session: one heavy thing at a time, batch
  device checks, shut down what it started, incremental builds, lint once at the end. See [rules.md](rules.md).
- **Ask before a second heavy process.** Before Claude runs an iOS command while an Android emulator, Gradle
  daemon or Kotlin daemon is up (or an Android command while an iOS Simulator or `xcodebuild` is up), you get a
  permission prompt. It also asks when `pmset` reports throttling. It never blocks on its own.
- **Leftover report.** At the end of each turn it lists simulators, emulators, Gradle/Kotlin daemons and
  Metro/Expo servers that are still running. It kills nothing.

## Install

At the prompt of a Claude Code terminal session:

```
/plugin install dont-fry-my-pc --marketplace codingwolf-at/dont-fry-my-pc
```

Answer `y` to add the marketplace, then pick a scope. From a shell:

```bash
claude plugin install dont-fry-my-pc --marketplace codingwolf-at/dont-fry-my-pc
```

In the desktop app, where `/plugin` does not run: click + next to the prompt box, then Plugins, Add marketplace
with `codingwolf-at/dont-fry-my-pc`, then Add plugin.

While the repository is private, the install works only for people who can read it on GitHub and whose machine
already holds a git credential for github.com (an SSH key, or `gh auth login` then `gh auth setup-git`).

To run it from a local clone instead:

```bash
claude --plugin-dir /path/to/dont-fry-my-pc
```

## Change the watched commands

Copy [patterns.conf](patterns.conf) to `~/.claude/dont-fry-my-pc/patterns.conf` and edit it. Each line is
`ios` or `android`, then an extended regex matched against the Bash command.

## Test

```bash
bash test/run.sh
```

## Limits

- macOS first. On Linux the checks still run, but there is no heat check and no iOS.
- Command matching is by pattern. A custom script that builds iOS under another name is not caught; add it to
  `patterns.conf`. `flutter run` is not watched, as its platform can't be told from the command.
- Needs `jq` to read the command exactly (built into macOS 15 and later); without it the hook matches the raw
  hook input.
