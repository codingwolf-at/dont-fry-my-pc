<h1 align="center">dont-fry-my-pc</h1>

<p align="center"><b>Claude Code asks before it melts your laptop.</b></p>

<p align="center">
  <a href="https://github.com/codingwolf-at/dont-fry-my-pc/actions/workflows/test.yml"><img src="https://github.com/codingwolf-at/dont-fry-my-pc/actions/workflows/test.yml/badge.svg" alt="Tests"></a>
  <img src="https://img.shields.io/badge/platform-macOS%20%7C%20Linux-lightgrey" alt="Platform: macOS and Linux">
  <img src="https://img.shields.io/badge/Claude%20Code-plugin-d97757" alt="Claude Code plugin">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT"></a>
</p>

<p align="center">
  <img src="assets/hero.svg" width="860" alt="Before npx expo run:ios, dont-fry-my-pc asks because an Android emulator and a Gradle daemon are already running. At the end of the turn it reports that the iOS Simulator and Metro are still running.">
</p>

<!-- DEMO GIF: the owner will add a recording here (the ask prompt, then the leftover report). -->

Claude Code is happy to start an iOS build while an Android emulator is still up, leave a dev server and a
Gradle daemon running after it is done, and kick off a Docker build on a laptop that is already throttling. On a
fanless MacBook Air, an older Intel Mac or an 8–16 GB laptop, that means heat, swapping and a slow machine.

```bash
claude plugin install dont-fry-my-pc --marketplace codingwolf-at/dont-fry-my-pc
```

## Without and with

| Without the plugin | With it |
| --- | --- |
| Claude starts an iOS build while the Android emulator and Gradle are still up. | You're asked first, with what's running named, and decide. |
| Simulators, dev servers and Gradle daemons keep running after Claude is done. | At the end of the turn you see what's still running, once, not every turn. |
| A Docker or Rust build starts on a Mac that's already throttling or swapping. | You're asked to wait when the machine is hot, loaded or short of memory. |
| Claude has no idea your machine is fragile. | Every session starts with short rules: one heavy thing at a time, shut down what you started. |
| "What's heating my Mac?" means digging in Activity Monitor. | Say "cool down": Claude lists the heavy things running and whatever else is using the most CPU, and stops only what you pick. |

It never blocks anything and never kills anything on its own. Light commands, and heavy ones at a quiet moment,
run without a prompt.

## Who it's for

- Fanless MacBook Airs, older Intel Macs and 8–16 GB laptops.
- Mobile developers juggling the iOS Simulator, the Android emulator, Gradle and Metro.
- Anyone who has heard their fan spin up because Claude ran two builds at once.

It works on macOS and Linux. Windows is not supported.

## What it does

Three hooks and one skill:

- **Rules at session start** (SessionStart hook). Claude gets a short rule block every session: tests and checks
  scoped to what changed, one heavy command at a time, no watchers or dev servers it was not asked for, big merges
  in batches, narrow searches, and how to live with the hooks below. The text is in [rules.md](rules.md), in three
  sets: `core` (any project, on by default), `mobile` (simulators, emulators, Gradle, Metro) and `strict` (no
  subagents for work one session can do, checks once at the end, full test suite only when asked).
- **Ask before a heavy command** (PreToolUse hook on Bash). When Claude is about to run a heavy command, such as
  an iOS or Android build, `docker build`, `cargo build` or a Playwright run, you get a permission prompt if
  something heavy of another group is already running, or if the machine is under strain. For example, before
  `npx expo run:ios` while an Android emulator and a Gradle daemon are up, the prompt gives this reason:

  ```
  dont-fry-my-pc: already running: Android emulator, Gradle daemon. Shut it down first, or allow this to run both.
  ```

  Under strain it adds a line such as:

  ```
  dont-fry-my-pc: the machine is under strain (high CPU load: 9.10 on 8 cores). Consider waiting before this ios command.
  ```

  You allow or deny it as with any permission prompt. Light commands and heavy commands at a quiet moment run
  without a prompt.
- **Leftover report** (Stop hook). At the end of a turn, if heavy processes are still running, you see one line:

  ```
  dont-fry-my-pc: still running: iOS Simulator, Metro/Expo dev server. Shut down what you no longer need.
  ```

  It kills nothing. It reports a list once per session and stays quiet while that list stays the same, so a dev
  server you keep running on purpose is mentioned once, not after every turn. It reports again when the list
  changes.
- **Cool down** (skill, `/dont-fry-my-pc:cooldown`). See [Cool down](#cool-down).

**Slow mode** (the default, setting `mode`). A heavy command runs at low priority, with no prompt: on macOS
through `taskpolicy -c utility`, on Linux through `chrt -i 0` (runs only when the CPU is otherwise idle), or
`nice -n 19` where `chrt` is missing; with neither, unchanged. Child processes inherit it. It keeps your other
apps responsive and costs nothing when the machine is otherwise idle, but by itself it does not cool the machine:
the same work still runs on the same cores. Only when the machine is already under strain are you asked, and if
you allow the command it runs in background mode (`taskpolicy -b`, efficiency cores only), which is 4 to 8 times
slower. You are also asked when another heavy job is busy on the machine, whoever started it (this session,
another Claude session, a subagent, or you in a terminal), in any group including the command's own: a `job` line
of [patterns.conf](patterns.conf) (test runner, typecheck or lint, build, xcodebuild, docker build/up,
Playwright/Cypress) whose processes and their children use 25% CPU or more. A test runner or typechecker in watch
mode sitting idle stays below that and does not ask. The setting `ask_when_busy` turns this ask off. Before a
subagent starts, you are also asked while the machine is under strain (modes `slow` and `ask`). It works through Claude Code's
session env file, which is not a documented interface: if a Claude Code update breaks it, you get one notice per
session saying heavy commands run at normal priority. Set `mode` to `ask` for the 0.2.0 behaviour, or `rules`
for the rule block only.

**Worker caps** (setting `core_budget`). Fewer workers is what cuts heat. The cap N is half the online cores by
default (1, 1, 2, 4 and 5 on 1, 2, 4, 8 and 10 cores) or a quarter (1, 1, 1, 2, 2), rounded down and at least 1.
In modes `slow` and `ask` these are set for every Bash command Claude runs, unless you already set them:
`CARGO_BUILD_JOBS` (cargo), `RUST_TEST_THREADS` (Rust tests), `PYTEST_XDIST_AUTO_NUM_WORKERS` (pytest-xdist
`-n auto`) and `TURBO_CONCURRENCY` (turbo, only below its default of 10). Note that these environment variables win over the same setting in a project's own config (such as
`.cargo/config.toml` or `turbo.json`). jest, vitest, Gradle and xcodebuild have no such variable, and Go's
`GOFLAGS` would replace flags saved with `go env -w`, so for these the rule block gives Claude the exact flags
(`go build` and `go test` `-p N`), and capping them relies on Claude passing them. make (1 job by default), nx (3 by
default, and `NX_PARALLEL` overrides `nx.json`), eslint (one thread by default), tsc and webpack are left alone.
`core_budget` `all` sets no caps.

Strain means any of:

- macOS throttling: `pmset -g therm` reports a CPU speed limit below 100, or a recorded thermal or performance
  warning level.
- A 1-minute load average at or above the number of CPU cores (times `strain_load_per_core`).
- Memory pressure: on macOS, the kernel's memory pressure level at "warn" or worse; on Linux, less than 10% of
  memory available (`MemAvailable` in `/proc/meminfo`).

Watched commands and processes are grouped: `ios`, `android`, `docker`, `rust`, `browser`, and for general dev
work in any language `install` (npm, pnpm, yarn, pip, uv, bundle, composer, ...), `test` (npm test, jest, vitest,
pytest, go test, rspec, ...), `check` (tsc, eslint, mypy, ruff, go vet, ...) and `build` (npm run build, next
build, webpack, go build, mvn, gradle, make, cmake --build, bazel, dotnet build, turbo, nx, lerna, pnpm -r, ...).
Dev servers and watchers (Metro/Expo, Vite, Next.js, webpack dev server, npm run dev, nodemon, ...) are only
listed in the leftover report; a test runner or typecheck in watch mode is listed with its group. A command waits for heavy things of other groups, and for
builds in progress of its own group, so a second iOS build while `xcodebuild` runs also asks, but an iOS build
with only the iOS Simulator booted does not. The full list is in [patterns.conf](patterns.conf).

## Install

From a shell:

```bash
claude plugin install dont-fry-my-pc --marketplace codingwolf-at/dont-fry-my-pc
```

This adds the marketplace and installs the plugin for your user. Or in two steps:

```bash
claude plugin marketplace add codingwolf-at/dont-fry-my-pc
```

```bash
claude plugin install dont-fry-my-pc@dont-fry-my-pc
```

Inside a Claude Code terminal session:

```
/plugin install dont-fry-my-pc --marketplace codingwolf-at/dont-fry-my-pc
```

It shows the plugin's details, where you pick a scope (user, project or local).

A shell install leaves the [settings](#settings) unset, so the defaults apply; they are fine to start with.
Restart Claude Code after installing.

Desktop app (Code tab): a user-scope install from the shell command above also applies to local sessions in the
desktop app. The app also has a plugin browser (the + next to the prompt box, then Plugins); it may not offer a
way to add this marketplace there, so the shell command is the reliable route.

To run it from a local clone without installing:

```bash
claude --plugin-dir /path/to/dont-fry-my-pc
```

## Settings

| Setting | Default | Meaning |
| --- | --- | --- |
| `rule_block` | `true` | Give Claude the rule block at session start. |
| `rule_sets` | `core` | Rule sets in the block: `core`, `mobile`, `strict`, for example `core,mobile`. Unknown names are ignored. |
| `mode` | `slow` | `slow`: heavy commands run at low priority, ask only under strain or while another heavy job is busy (see [Slow mode](#what-it-does)). `ask`: ask before a heavy command while another heavy group runs or the machine is under strain, as in 0.2.0. `rules`: rule block only. |
| `ask_when_busy` | `true` | Ask before a heavy command while another heavy job is busy (see [Slow mode](#what-it-does)); in mode `ask`, the ask for another heavy group running. `false` lets heavy jobs stack. |
| `core_budget` | `half` | Share of CPU cores heavy tools may use: `half`, `quarter` or `all` (no caps). See [Worker caps](#what-it-does). |
| `ask_prompt` | `true` | Replaced by `mode`. `false` counts as `mode` `rules` while `mode` is not set. |
| `leftover_report` | `true` | Report heavy processes still running at the end of a turn. |
| `strain_load_per_core` | `1.0` | Strain when the 1-minute load average is at or above this many per core. |
| `strain_mem_level` | `2` | macOS: strain at or above this memory pressure level (1 normal, 2 warn, 4 critical). |
| `strain_mem_avail_pct` | `10` | Linux: strain when available memory is below this percent of total. |

A switch is off only when set to `false`, `0`, `off` or `no`. A threshold that is not a plain non-negative number
keeps its default.

Ways to change them:

- In a session: `/plugin configure dont-fry-my-pc`, or `/config`, which has one row per setting.
- At install: `--config`, repeated per setting, for example
  `claude plugin install dont-fry-my-pc --marketplace codingwolf-at/dont-fry-my-pc --config rule_sets=core,strict`.
- From a shell after install: `claude plugin configure dont-fry-my-pc@dont-fry-my-pc` lists which settings are
  set; to save, pass JSON on stdin. Every value must be a string, switches and numbers included:

  ```bash
  echo '{"rule_sets":"core,strict","ask_prompt":"false","strain_load_per_core":"0.8"}' | claude plugin configure dont-fry-my-pc@dont-fry-my-pc --values-stdin
  ```

  An empty value does not reset a setting. To go back to a default, save the default value from the table, or
  reinstall the plugin.

Restart Claude Code after a change.

## Cool down

Run `/dont-fry-my-pc:cooldown`, or ask Claude to "cool down" or "shut everything down". Claude runs a read-only
status script that prints the strain state and each heavy thing running (label, group, PIDs), shows you the list,
and asks which to stop.

The list also has a "Busy now" part: whatever else uses 25% of a core or more right now, whatever its name (an
indexer, a stuck `node`, a language server, an app), top 5, with CPU, memory and PID. A process and its children of
the same name are one line (`Google Chrome (app, may hold unsaved work): 65% CPU, 3.0 GB, PID 800 (12 processes)`).
System processes, anything owned by root or another user, and Claude itself are shown with `-` instead of a
number, and Claude never offers to stop them. For an app, Claude says it may hold unsaved work and quits it the
normal way (`osascript -e 'quit app "..."'`), so it can ask you to save. On Linux `ps` gives the CPU use averaged
over the process's whole life, so a long-running process that only just got busy may not show. It stops only what you pick, the gentle way first: `xcrun simctl shutdown all`,
`adb emu kill`, `./gradlew --stop`, or `kill -INT` (like Ctrl-C) for builds and dev servers, then `kill -TERM` if
that does not work. It warns before stopping a build in progress, and never uses `kill -9` unless you ask.

You can run the status script yourself:

```bash
bash skills/cooldown/status.sh
```

## Change the watched commands

Copy [patterns.conf](patterns.conf) to `~/.claude/dont-fry-my-pc/patterns.conf` and edit it; your copy replaces
the default entirely. Each line is one of:

- `cmd <group> <regex>`: a Bash command that starts something heavy.
- `proc <group> <label> = <regex>`: something heavy that may be running, matched against full process command
  lines like `pgrep -f`.
- `job <group> <label> = <regex>`: like `proc`, but a build in progress, so it also holds back its own group.

Groups are the defaults (`ios`, `android`, `docker`, `rust`, `browser`) or any name you choose. Before a `cmd`
runs you are asked, in mode `slow`, if a `job` of any group is busy (25% CPU or more with its children); in mode
`ask`, if a `proc` or `job` of another group is running, or a `job` of its own group. Group `-` is
only listed in the leftover report. Regexes are extended (`grep -E`). Lines starting with `#` are ignored.

`cmd` regexes skip the parts of a command (split at `;`, `&`, `|` and new lines) that start with `echo`,
`printf`, `cat`, `head`, `tail`, `less`, `ls`, `wc`, `type`, `grep`, `egrep`, `fgrep`, `rg`, `git`, `gh`, `man`,
`which`, `command` or `cd`, so `git commit -m "fix run:ios"` does not ask. Parts with a word `-h`, `--help` or
`--version` are skipped too.

## Uninstall

```bash
claude plugin uninstall dont-fry-my-pc@dont-fry-my-pc
```

```bash
claude plugin marketplace remove dont-fry-my-pc
```

Removing the marketplace also uninstalls plugins installed from it. Uninstalling from the last scope deletes the
plugin's stored settings and data. If you made a `~/.claude/dont-fry-my-pc/patterns.conf`, delete it by hand.

## Privacy

The plugin is a few bash scripts. They make no network requests and send nothing anywhere. They read:

- the hook input Claude Code passes them: the Bash command Claude is about to run, and the session id;
- process command lines, through `pgrep -f` and `ps`, to check whether each pattern matches and, for the cool-down
  status, which processes use the most CPU and memory;
- `pmset -g therm`, `sysctl vm.loadavg` and `sysctl kern.memorystatus_vm_pressure_level` on macOS, and
  `/proc/loadavg` and `/proc/meminfo` on Linux, plus the CPU core count from `getconf`;
- `patterns.conf` (yours if present) and `rules.md`.

They write one small file per session in the plugin's data folder (or `$TMPDIR` if Claude Code does not provide
one) holding the labels from the last leftover report, so the report is not repeated. Files older than a week
are deleted.

What they print (the rule block, the prompt reason, the leftover report, the status script output) becomes part
of your Claude Code session like any other hook or command output.

## Requirements and limits

- macOS or Linux, with `bash` at `/bin/bash` and `pgrep`. Windows is not supported.
- `jq` lets the ask hook read the exact command from the hook input. Recent macOS versions include it at
  `/usr/bin/jq`; on Linux install it from your package manager. Without it the hook matches the raw hook input,
  which works for the default patterns but can also match text outside the command.
- A Claude Code version with plugin settings (`userConfig`). The one-step `claude plugin install ... --marketplace`
  needs 2.1.292 or later. Checked with 2.1.332.
- Linux has no temperature check; only load and memory count as strain. The Linux checks have been tested
  against fake `/proc` files, not on a real Linux machine.
- Asking and the leftover report match by pattern. A custom script that builds under another name is not caught
  there; add it to `patterns.conf`. Only the cool-down status also lists hogs by CPU use. The leftover report
  stays by pattern: a command sent to the background with `&` or `nohup`, or a daemon, loses its link to Claude
  once its shell exits, so an unlisted hog can't be told apart from an app you are using. `flutter run` is not watched, as its platform can't be told from the command.
- Only Bash commands that Claude runs are checked. Builds you start yourself, or that an IDE starts, are seen
  only as running processes.
- Checks use `pgrep`, `pmset` and `sysctl` only, so they never wake a service (no `simctl` calls). A missing tool
  or file counts as no strain.

## Test

```bash
bash test/run.sh
```

It fakes `pgrep`, `pmset`, `sysctl`, `getconf` and `/proc`, so it needs no simulator, emulator or real load, and
leaves your settings and `patterns.conf` alone.

## FAQ

**Does it kill anything?** Never on its own. The leftover report only tells you. The cool-down skill stops only
what you pick, the gentle way first.

**Does it slow Claude down?** Barely. Before each Bash command it matches the command against a short pattern
list, about 1 to 2 ms inside the command's shell. Only a heavy command adds a few `sysctl` reads and one `ps`
(about 30 to 40 ms in all; in mode `ask` a `pgrep` per watched process).

**What happens with `claude -p` or in CI, where nobody can answer the prompt?** Claude Code treats the "ask" as a
denial. Claude sees the reason, doesn't run the command, and tells you. Set `mode` to `rules` if you want those runs to go
through.

**Why did it ask before `echo` or a commit message mentioning a build?** It shouldn't: parts of a command that start
with `echo`, `printf`, `grep`, `rg`, `git` and a few others are skipped. If you still see a false ask,
[open an issue](https://github.com/codingwolf-at/dont-fry-my-pc/issues/new/choose).

**My build tool isn't caught.** Add it to your own `patterns.conf`; see
[Change the watched commands](#change-the-watched-commands).

## Contributing

Bug reports and pattern additions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. See [LICENSE](LICENSE).
