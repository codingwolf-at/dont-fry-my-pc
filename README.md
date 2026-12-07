<h1 align="center">dont-fry-my-pc</h1>

<p align="center"><b>Keeps Claude Code from taking over a weak machine.</b></p>

<p align="center">
  <a href="https://github.com/codingwolf-at/dont-fry-my-pc/actions/workflows/test.yml"><img src="https://github.com/codingwolf-at/dont-fry-my-pc/actions/workflows/test.yml/badge.svg" alt="Tests"></a>
  <img src="https://img.shields.io/badge/platform-macOS%20%7C%20Linux-lightgrey" alt="Platform: macOS and Linux">
  <img src="https://img.shields.io/badge/Claude%20Code-plugin-d97757" alt="Claude Code plugin">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License: MIT"></a>
</p>

<p align="center">
  <img src="assets/demo.gif" width="860" alt="Recording of a real Claude Code session. Asked to run the cart tests while a build is busy, Claude tries jest cart --maxWorkers=4 and dont-fry-my-pc asks first: already running: Build. The user picks No and says the build has just finished; Claude runs the tests, which pass. At the end of the turn the plugin reports that a Vite dev server is still running.">
</p>

On a fanless MacBook Air, an older Intel Mac or an 8–16 GB laptop, Claude Code can make the machine unusable:

- It runs the whole test suite, or several suites at once, when a few test files would do.
- It typechecks, lints or builds the whole monorepo after a one-line change.
- Several Claude sessions or subagents run heavy commands at the same time.
- Dev servers, watchers, simulators and build daemons keep running after it is done.

The result is a hot machine, a stuttering browser and editor, and swapping. This plugin makes Claude do less heavy
work, makes the heavy work it does run politely, and asks you when the machine is already struggling.

```bash
claude plugin install dont-fry-my-pc --marketplace codingwolf-at/dont-fry-my-pc
```

## Without and with

| Without the plugin | With it |
| --- | --- |
| Claude runs the whole test suite or a whole-repo typecheck after a small change. | Every session starts with short rules: test and check only what changed, one heavy command at a time. |
| A test run or build takes every core, and your other apps stutter. | Heavy commands run at low priority, and common tools get half the cores, so other apps stay responsive. |
| Two sessions or subagents start heavy jobs at the same time. | Before a second heavy command you're asked, with what's already busy named. |
| Heavy work starts on a machine that's already throttling, loaded or short of memory. | You're asked first. On macOS, a command you allow then runs on the efficiency cores only. |
| Dev servers, watchers and simulators keep running after Claude is done. | At the end of the turn you see what's still running, once, not every turn. |
| "What's heating my machine?" means digging in Activity Monitor. | Say "cool down": Claude lists the heavy things running and whatever else uses the most CPU, and stops only what you pick. |

It never kills anything on its own and never refuses a command itself: it only asks, and you decide.

## Who it's for

- Anyone running Claude Code on a fanless MacBook Air, an older Intel Mac or an 8–16 GB laptop.
- Any kind of dev work: web and Node projects, Python, Go, Rust, JVM, .NET, Ruby, PHP, C/C++, Docker, and iOS and
  Android apps.
- People who run several Claude sessions or subagents at once.

It works on macOS and Linux. Native Windows is not supported. WSL should work, since it is Linux, but nobody
has tested it: reports are welcome.

## What it does

In the order you meet it. The examples are the plugin's exact messages.

### 1. Rules at session start

Claude gets a short rule block at the start of every session. The text is in [rules.md](rules.md), in three sets:

- `core` (on by default): test only what changed and run the full suite once at the end; scope typecheck, lint
  and build to the changed packages; one heavy command at a time, no heavy commands spread over subagents; no
  watch modes or dev servers unless you asked, and shut down what it started; big merges in batches, lockfiles
  regenerated once at the end; narrow searches; incremental builds; how to handle the plugin's low priority and
  its `dont-fry-my-pc:` asks.
- `mobile` (opt-in): never an iOS build, an Android build, a simulator and an emulator together; batch device
  checks; shut down simulators, emulators, Metro and Gradle/Kotlin daemons when done.
- `strict` (opt-in): no subagents for work one session can do; typecheck, lint and format once at the end; the
  full test suite only when you ask; read only the files the task needs.

The block ends with the worker cap for this machine (see [Worker caps](#3-worker-caps)), for example:

```
- Worker cap on this machine is 4. Pass it yourself: jest and vitest `--maxWorkers=4`, Gradle `--max-workers=4`, `go build` and `go test` `-p 4`, xcodebuild `-jobs 4` and `-maximum-parallel-testing-workers 4`.
```

Rules are the only lever on how much work Claude chooses to do, and Claude follows them most of the time, not
always.

### 2. Heavy commands at low priority

When Claude runs a heavy command (a test run, typecheck, lint, build, package install, iOS or Android build,
Docker build, Rust build, browser tests; see [What counts as heavy](#what-counts-as-heavy)), it runs at low
priority, with no prompt:

- macOS: `taskpolicy -c utility`. Your other apps keep their full speed; on an otherwise idle machine the command
  runs as fast as before.
- Linux: `chrt -i 0` (runs only when the CPU is otherwise idle), or `nice -n 19` where `chrt` is missing.
- With neither tool, the command runs unchanged.

Child processes inherit the priority. Light commands are not touched.

This works through Claude Code's session env file, a file whose text Claude Code puts in front of every Bash
command. That is not a documented interface. If a Claude Code update breaks it, you see one notice per session:

```
dont-fry-my-pc: low priority is not being applied (Claude Code's Bash shell did not run the plugin's env file line), so heavy commands run at normal priority. Set mode to ask to be asked before them instead.
```

If you install or enable the plugin while a session is running, its session start steps have not run there, and you
see this once instead:

```
dont-fry-my-pc: the plugin was loaded after this session started, so its rules, worker caps and low priority are not active here. Start a new session to get them.
```

### 3. Worker caps

Low priority alone does not cool the machine: the same work still runs on the same cores. Fewer workers is what
reduces load and heat. The cap is half the online cores by default (1, 1, 2, 4 and 5 on 1, 2, 4, 8 and 10 cores),
or a quarter with `core_budget` `quarter` (1, 1, 1, 2 and 2), rounded down and at least 1.

- Set for every Bash command Claude runs, unless you already set them: `CARGO_BUILD_JOBS` (cargo),
  `RUST_TEST_THREADS` (Rust tests), `PYTEST_XDIST_AUTO_NUM_WORKERS` (pytest-xdist `-n auto`) and
  `TURBO_CONCURRENCY` (turbo, only when the cap is below its default of 10). These environment variables win over
  the same setting in a project's own config, such as `.cargo/config.toml` or `turbo.json`.
- jest, vitest, Gradle and xcodebuild have no such variable, and Go's `GOFLAGS` would replace flags saved with
  `go env -w`, so the rule block gives Claude the exact flags instead (the line above). These are capped only when
  Claude passes them.
- make (1 job by default), nx (3 by default), eslint (one thread by default), tsc and webpack are left alone.

`core_budget` `all` sets no caps and leaves out the rule line.

### 4. An ask before a heavy command, only when it matters

Before a heavy command you get a permission prompt in two cases:

- **Another heavy job is busy**: a running test runner, typecheck or lint, build, `xcodebuild`, `docker build` or
  `docker compose up`, or Playwright/Cypress run (a `job` line in [patterns.conf](patterns.conf)) whose processes
  and their children use 25% CPU or more, whoever started it: this session, another Claude session, a subagent,
  or you in a terminal. A test runner or typechecker idling in watch mode stays below that and does not count.

  ```
  dont-fry-my-pc: already running: Build. Wait for it to finish, or allow this to run both. If you allow it, it runs in background mode: much slower, but easier on the machine.
  ```

- **The machine is under strain** (see [Strain](#strain)):

  ```
  dont-fry-my-pc: the machine is under strain (high CPU load: 9.10 on 8 cores). Consider waiting before this test command. If you allow it, it runs in background mode: much slower, but easier on the machine.
  ```

You allow or deny it as with any permission prompt. If you allow it, on macOS the command runs in background mode
(`taskpolicy -b`): efficiency cores only, about 4 to 8 times slower, much less load. On Linux it stays at the low
priority of step 2. Background mode applies only to the command you allowed, once. The setting `ask_when_busy`
turns off the first case.

If you answer No, Claude Code stops the turn ("Interrupted · What should Claude do instead?") and Claude is not
told why. Tell it what to do next, for example: `wait for the build to finish, then run them`.

### 5. An ask before a subagent under strain

Before Claude starts a subagent while the machine is under strain, you are asked:

```
dont-fry-my-pc: the machine is under strain (memory pressure). A subagent adds more work; consider waiting before starting it.
```

It does not count or limit subagents otherwise.

### 6. Leftover report

At the end of a turn, if heavy things are still running (anything in [patterns.conf](patterns.conf), dev servers
and watchers included), you see one line:

```
Stop says: dont-fry-my-pc: still running: Test runner, Vite dev server. Shut down what you no longer need.
```

It kills nothing. It reports a list once per session and stays quiet while that list stays the same, so a dev
server you keep running on purpose is mentioned once, not after every turn. It reports again when the list
changes.

### 7. Cool down

Say "cool down", "my Mac is hot" or "shut everything down", or run `/dont-fry-my-pc:cooldown`. See
[Cool down](#cool-down).

### Strain

The machine is under strain when any of these holds:

- macOS throttling: `pmset -g therm` reports a CPU speed limit below 100, or a recorded thermal or performance
  warning level.
- The 1-minute load average is at or above the number of CPU cores (times `strain_load_per_core`).
- Memory pressure: on macOS, the kernel's memory pressure level at "warn" or worse; on Linux, less than 10% of
  memory available (`MemAvailable` in `/proc/meminfo`).

A missing tool or file counts as no strain.

### What counts as heavy

Commands and processes are listed in [patterns.conf](patterns.conf), in groups:

- `install`: npm, pnpm, yarn and bun installs, pip, uv, poetry, pipenv, pdm, conda, bundle, gem, composer,
  `go get` and `go mod download`/`tidy`, `dotnet restore`, `pod install`.
- `test`: jest, vitest, mocha, pytest, tox, phpunit, rspec, ctest, `go test`, `dotnet test`, `npm test`
  and the `test`/`e2e` scripts of package managers and monorepo runners, and more.
- `check`: tsc, vue-tsc, svelte-check, eslint, oxlint, biome, prettier, mypy, pyright, ruff, golangci-lint,
  `go vet`, rubocop, phpstan, clang-tidy, and `lint`/`typecheck` scripts.
- `build`: webpack, rollup, esbuild, vite/next/nuxt/astro/react-router builds, mvn, gradle, bazel, make,
  `cmake --build`, `go build`, `dotnet build`, turbo, nx, lerna, `pnpm -r`/`--filter`, `npm --workspaces`, and `build` scripts.
- `ios`, `android`, `docker`, `rust`, `browser`: xcodebuild and simulators, Gradle and emulators, `docker build`
  and `docker compose up`, cargo, Playwright and Cypress.
- Group `-`: dev servers and watchers (Metro/Expo, Vite, Next.js, React Router, webpack dev server, `npm run dev`,
  nodemon, Django, Flask, Rails, ...), only listed in the leftover report.

Parts of a command that only print, list or search text are skipped (see
[Change the watched commands](#change-the-watched-commands)), so `git commit -m "fix the build"` is not heavy.

### Modes

The setting `mode` picks how much of the above runs:

- `slow` (default): everything above.
- `ask`: the 0.2.0 behaviour. No low priority. Before a heavy command you are asked while something of another
  group is running (busy or not, `proc` and `job` lines), or a `job` of its own group, or under strain. Worker caps,
  the subagent ask, rules and the leftover report as in `slow`. Example:

  ```
  dont-fry-my-pc: already running: Android emulator, Gradle daemon. Shut it down first, or allow this to run both.
  ```

- `rules`: no low priority, no environment caps, no asks. Only the rule block and the leftover report.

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

To upgrade, refresh the marketplace, then update the plugin:

```bash
claude plugin marketplace update dont-fry-my-pc
```

```bash
claude plugin update dont-fry-my-pc@dont-fry-my-pc
```

Restart Claude Code after upgrading.

If you installed 0.3.0 early and `claude plugin update` says it is already at the latest version, uninstall and
install again: `claude plugin uninstall dont-fry-my-pc@dont-fry-my-pc`, then
`claude plugin install dont-fry-my-pc@dont-fry-my-pc`.

Upgrading from 0.2.0: the default mode is now `slow`, and the mobile rules are opt-in. See
[CHANGELOG.md](CHANGELOG.md).

## Settings

| Setting | Title in `/plugin` | Default | Meaning |
| --- | --- | --- | --- |
| `mode` | Heavy command mode | `slow` | `slow`: heavy commands at low priority, ask only under strain or while another heavy job is busy. `ask`: no low priority, ask while another heavy group runs or under strain (0.2.0). `rules`: rule block and leftover report only. See [Modes](#modes). Any other value counts as `slow`. |
| `core_budget` | Core budget | `half` | Share of CPU cores heavy tools may use: `half`, `quarter` or `all` (no worker caps). Any other value counts as `half`. See [Worker caps](#3-worker-caps). |
| `ask_when_busy` | Ask when another heavy job runs | `true` | Ask before a heavy command while another heavy job is busy (in mode `ask`: while another heavy group runs). `false` lets heavy jobs stack; the strain ask stays. |
| `rule_block` | Rule block | `true` | Give Claude the rule block at session start. |
| `rule_sets` | Rule sets | `core` | Rule sets in the block: `core`, `mobile`, `strict`, for example `core,mobile`. Unknown names are ignored. |
| `leftover_report` | Leftover report | `true` | Report heavy processes still running at the end of a turn. |
| `strain_load_per_core` | Load per core | `1.0` | Strain when the 1-minute load average is at or above this many per core. |
| `strain_mem_level` | macOS memory pressure level | `2` | macOS: strain at or above this memory pressure level (1 normal, 2 warn, 4 critical). |
| `strain_mem_avail_pct` | Linux available memory % | `10` | Linux: strain when available memory is below this percent of total. |
| `ask_prompt` | Ask before heavy commands (old) | `true` | Replaced by `mode`. `false` counts as `mode` `rules` while `mode` is not set. |

A switch is off only when set to `false`, `0`, `off` or `no`. A threshold that is not a plain non-negative number
keeps its default.

Ways to change them:

- In a session: `/plugin configure dont-fry-my-pc`, or `/config`, which has one row per setting.
- At install: `--config`, repeated per setting, for example
  `claude plugin install dont-fry-my-pc --marketplace codingwolf-at/dont-fry-my-pc --config rule_sets=core,mobile`.
- From a shell after install: `claude plugin configure dont-fry-my-pc@dont-fry-my-pc` lists which settings are
  set; to save, pass JSON on stdin. Every value must be a string, switches and numbers included:

  ```bash
  echo '{"rule_sets":"core,mobile","core_budget":"quarter","strain_load_per_core":"0.8"}' | claude plugin configure dont-fry-my-pc@dont-fry-my-pc --values-stdin
  ```

  An empty value does not reset a setting. To go back to a default, save the default value from the table, or
  reinstall the plugin.

Restart Claude Code after a change.

## Cool down

Run `/dont-fry-my-pc:cooldown`, or ask Claude to "cool down" or "shut everything down". Claude runs a read-only
status script that prints the strain state and each heavy thing from [patterns.conf](patterns.conf) running
(label, group, PIDs, and "build in progress" for a `job`), shows you the list, and asks which to stop.

The list also has a "Busy now" part: whatever else uses 25% of a core or more right now, whatever its name (an
indexer, a stuck `node`, a language server, an app), top 5, with CPU, memory and PID. A process and its children of
the same name are one line, for example
`Google Chrome (app, may hold unsaved work): 65% CPU, 3.0 GB, PID 800 (12 processes)`. System processes, anything
owned by root or another user, and Claude itself are shown with `-` instead of a number, and Claude never offers
to stop them.

It stops only what you pick, the gentle way first: `xcrun simctl shutdown all`, `adb emu kill`, `./gradlew --stop`,
an app through `osascript -e 'quit app "..."'` so it can ask you to save, or `kill -INT` (like Ctrl-C) for builds,
dev servers and the rest, then `kill -TERM` if that does not work. It warns before stopping a build in progress or
an app that may hold unsaved work, and never uses `kill -9` unless you ask.

You can run the status script yourself:

```bash
bash skills/cooldown/status.sh
```

## Change the watched commands

Copy [patterns.conf](patterns.conf) to `~/.claude/dont-fry-my-pc/patterns.conf` and edit it; your copy replaces
the default entirely. Each line is one of:

- `cmd <group> <regex>`: a Bash command that starts something heavy. It runs at low priority and can ask.
- `proc <group> <label> = <regex>`: something heavy that may be running, matched against full process command
  lines like `pgrep -f`. Listed in the leftover report and the cool-down status; in mode `ask`, holds back
  commands of other groups.
- `job <group> <label> = <regex>`: like `proc`, but a heavy job in progress. In mode `slow`, a busy `job` of any
  group holds back every heavy command; in mode `ask`, a running `job` also holds back its own group.

Groups are the defaults (`install`, `test`, `check`, `build`, `ios`, `android`, `docker`, `rust`, `browser`) or
any name you choose. Group `-` is only listed in the leftover report. Regexes are extended (`grep -E`). Lines
starting with `#` are ignored.

`cmd` regexes skip the parts of a command (split at `;`, `&`, `|` and new lines) whose command word is `echo`,
`printf`, `cat`, `head`, `tail`, `less`, `ls`, `wc`, `type`, `grep`, `egrep`, `fgrep`, `rg`, `git`, `gh`, `man`,
`which`, `command`, `.`, `source`, `[`, `test` or `cd`, so `git commit -m "fix run:ios"` is not heavy. Parts with a
word `-h`, `--help` or `--version` are skipped too.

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
- in mode `slow`, inside the shell of each Bash command Claude runs, that shell's command string (the command plus
  Claude Code's setup around it), to match it against `patterns.conf` and the background-mode marker below; it is
  not stored;
- the process list: in mode `slow`, before a heavy command, each process's PID, parent PID, CPU use and command line (`ps`), and
  `pgrep -f` matches for the leftover report and mode `ask`; for the cool-down status, also each process's owner
  and memory use, and your user id;
- `pmset -g therm`, `sysctl vm.loadavg` and `sysctl kern.memorystatus_vm_pressure_level` on macOS, and
  `/proc/loadavg` and `/proc/meminfo` on Linux, plus the CPU core count from `getconf`;
- `patterns.conf` (yours if present) and `rules.md`.

They write:

- up to two lines appended to Claude Code's session env file at session start (in modes `slow` and `ask`): one
  setting the worker cap variables, one that loads the low-priority script;
- small state files in the plugin's data folder (or `$TMPDIR/dont-fry-my-pc` if Claude Code does not provide
  one): per session, the labels from the last leftover report, and empty marker files saying that the session
  start steps ran, that low priority works and that a broken route was already reported. Files
  older than a week are deleted.
- in mode `slow`, when it asks before a heavy command, a background-mode marker in that folder
  (`throttle-<session id>.strong`) holding that command's text, in plain text. The next heavy command that runs
  deletes it: it runs in background mode only if it is that command. A later heavy command from Claude that
  needs no ask also deletes it.

What they print (the rule block, the prompt reasons, the notices, the leftover report, the status script output)
becomes part of your Claude Code session like any other hook or command output.

## Requirements and limits

Requirements:

- macOS or Linux, with `bash` at `/bin/bash`, `/bin/sh`, `awk`, `ps`, `pgrep` and `getconf`. Native Windows is
  not supported; WSL should work but is untested.
- Low priority uses `taskpolicy` on macOS (built in) and `chrt` or `nice` on Linux, and needs Claude Code to run
  Bash commands in zsh or bash.
- `jq` lets the ask hook read the exact command from the hook input. Recent macOS versions include it at
  `/usr/bin/jq`; on Linux install it from your package manager. Without it the hook matches the raw hook input,
  which works for the default patterns but can also match text outside the command.
- A Claude Code version with plugin settings (`userConfig`). The one-step `claude plugin install ... --marketplace`
  needs 2.1.292 or later. Checked with 2.1.332.

Limits:

- **Low priority is not cooling.** It keeps other apps responsive, but on an otherwise idle machine the work runs
  on the same cores at the same speed and makes the same heat. Worker caps reduce load, and on macOS background
  mode does, but only for a command you allowed under strain or while another job was busy.
- **Worker caps partly depend on Claude.** The environment variables cover cargo, Rust tests, pytest-xdist and
  turbo. For jest, vitest, Gradle, Go and xcodebuild the cap is a rule line, and works only when Claude passes the
  flag. make, nx, eslint, tsc and webpack are not capped.
- **The low-priority route relies on undocumented Claude Code behaviour** (the session env file being run in the
  shell of each Bash command). If an update breaks it, you get one notice per session and heavy commands run at
  normal priority; set `mode` to `ask` to be asked instead.
- **Slower commands can hit Claude Code's command timeout** (2 minutes by default). Claude Code then moves the
  command to the background rather than stopping it, and Claude gets a notice instead of the output; the rule block tells Claude to run
  long commands in the background or with a longer timeout.
- **Claude's own file reads and searches can't be throttled.** Its Read, Grep and Glob tools run inside Claude
  Code, not as Bash commands. Only the rules (narrow searches, merges in batches) address them.
- **Busy detection only sees jobs that have a `job` pattern.** A custom build script, a dev server or an emulator
  does not count as busy in mode `slow`; add a `job` line for your own tools. On Linux `ps` gives CPU use averaged
  over a process's whole life, so a long-running process that only just got busy may not count, and one that was
  busy earlier may still count; the same holds for the cool-down "Busy now" list.
- **Only Bash commands that Claude runs are slowed or asked about.** Builds you or an IDE start are seen only as
  running processes. A command is split at `;`, `&` and `|` without parsing quotes, so a quoted separator can
  split it wrongly. `flutter run` is not watched, as its platform can't be told from the command.
- **The leftover report matches by pattern only.** A command sent to the background with `&` or `nohup`, or a
  daemon, loses its link to Claude once its shell exits, so an unlisted process can't be told apart from an app
  you are using. Only the cool-down status lists processes by CPU use.
- **Linux is tested in CI with fake tools**, on a GitHub Ubuntu runner with fake `/proc` files, `ps` and priority
  tools, not on real Linux hardware. Linux has no temperature check, only load and memory count as strain, and
  there is no background mode.
- Checks use `pgrep`, `ps`, `pmset`, `sysctl` and `/proc` only, so they never wake a service (no `simctl`, `adb`
  or `docker` calls).

## Test

```bash
bash test/run.sh
```

It fakes `pgrep`, `ps`, `pmset`, `sysctl`, `getconf`, `/proc` and the priority tools, so it needs no simulator,
emulator or real load, and leaves your settings and `patterns.conf` alone.

## FAQ

**Does it kill anything?** Never on its own. The leftover report only tells you. The cool-down skill stops only
what you pick, the gentle way first.

**Does it slow Claude down?** Barely. Before each Bash command a hook matches the command against the pattern list
(about 10 ms), and in mode `slow` the command's own shell does the same again (1 to 2 ms). A heavy command adds a
strain check and one `ps` read, about 60 ms in all. The heavy command itself runs at low priority, which costs
nothing on an otherwise idle machine.

**My tests got slow.** They run at low priority, so they wait while other apps want the CPU, and a capped tool
uses fewer workers. If you allowed a command under strain on macOS, it ran in background mode, about 4 to 8 times
slower. Set `core_budget` to `all` for no caps, or `mode` to `ask` or `rules` for no low priority.

**What happens with `claude -p` or in CI, where nobody can answer the prompt?** Claude Code treats the ask as a
denial. Claude sees the reason, doesn't run the command, and tells you. Set `mode` to `rules` if you want those
runs to go through.

**Why did it ask before `echo` or a commit message mentioning a build?** It shouldn't: parts of a command that start
with `echo`, `printf`, `grep`, `rg`, `git` and a few others are skipped. If you still see a false ask,
[open an issue](https://github.com/codingwolf-at/dont-fry-my-pc/issues/new/choose).

**My build tool isn't caught.** Add it to your own `patterns.conf`; see
[Change the watched commands](#change-the-watched-commands).

## Contributing

Bug reports and pattern additions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. See [LICENSE](LICENSE).
