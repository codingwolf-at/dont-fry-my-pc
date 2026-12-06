# dont-fry-my-pc

A Claude Code plugin for Macs that overheat or run short on memory: fanless MacBook Airs, older Intel Macs,
8–16 GB laptops doing mobile work.

- **Rules at session start.** Claude gets a short rule block every session: one heavy thing at a time, batch
  device checks, shut down what it started, incremental builds, lint once at the end. See [rules.md](rules.md).
- **Ask before a second heavy process.** Before Claude runs an iOS command while an Android emulator, Gradle
  daemon or Kotlin daemon is up (or an Android command while an iOS Simulator or `xcodebuild` is up), you get a
  permission prompt. It also asks when `pmset` reports throttling. It never blocks on its own.
- **Leftover report.** At the end of each turn it lists simulators, emulators, Gradle/Kotlin daemons and
  Metro/Expo servers that are still running. It kills nothing, and it stays quiet until that list changes, so
  a dev server you keep running on purpose is reported once per session, not after every turn.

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

## Cool down

Run `/dont-fry-my-pc:cooldown`, or ask Claude to "cool down" or "shut everything down". Claude shows the strain
state and each heavy thing running (label, group, PIDs), asks which to stop, and stops only what you pick, the
gentle way first (`xcrun simctl shutdown all`, `adb emu kill`, `./gradlew --stop`, Ctrl-C for builds and dev
servers). It warns before stopping a build in progress, and never force-kills unless you ask.

## Change the watched commands

Copy [patterns.conf](patterns.conf) to `~/.claude/dont-fry-my-pc/patterns.conf` and edit it; your copy replaces
the default. Things are grouped (`ios`, `android`, `docker`, `rust`, `browser`, or your own name), and each line is
one of:

- `cmd <group> <regex>`: a Bash command that starts something heavy.
- `proc <group> <label> = <regex>`: something heavy that may be running, matched like `pgrep -f`.
- `job <group> <label> = <regex>`: like `proc`, but a build in progress, so it also holds back its own group.

Before a `cmd` runs you are asked if a `proc` or `job` of another group is running, or a `job` of its own group.
Group `-` is only listed in the end-of-turn report. Regexes are extended (`grep -E`).

## Settings

| Setting | Default | Meaning |
| --- | --- | --- |
| `rule_block` | `true` | Give Claude the rule block at session start. |
| `rule_sets` | `core,mobile` | Rule sets in the block: `core` (any project), `mobile` (simulators, emulators, Gradle, Metro), `strict` (no parallel subagents or wide scans, lint once at the end). |
| `ask_prompt` | `true` | Ask before a heavy command while another heavy group runs or the machine is under strain. |
| `leftover_report` | `true` | Report heavy processes still running at the end of a turn. |
| `strain_load_per_core` | `1.0` | Strain when the 1-minute load average is at or above this many per core. |
| `strain_mem_level` | `2` | macOS: strain at or above this memory pressure level (1 normal, 2 warn, 4 critical). |
| `strain_mem_avail_pct` | `10` | Linux: strain when available memory is below this percent of total. |

Change them in `/config` (one row per setting), at install with `--config`, for example
`claude plugin install dont-fry-my-pc --marketplace codingwolf-at/dont-fry-my-pc --config rule_sets=core,strict`, or with
`claude plugin configure dont-fry-my-pc@dont-fry-my-pc`. A threshold that is not a plain number keeps its default.

## Test

```bash
bash test/run.sh
```

## Limits

- Strain means throttling reported by `pmset` (macOS), a 1-minute load average at or above the core count, or
  memory pressure (macOS pressure level "warn" or worse; on Linux under 10% of memory available). Linux has no
  temperature check, and the Linux checks have only run against fake `/proc` files.
- Command matching is by pattern. A custom script that builds iOS under another name is not caught; add it to
  `patterns.conf`. `flutter run` is not watched, as its platform can't be told from the command.
- Needs `jq` to read the command exactly (built into macOS 15 and later); without it the hook matches the raw
  hook input.
