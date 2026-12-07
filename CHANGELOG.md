# Changelog

## 0.3.2 (2026-12-07)

### Fixes

- **React Router is watched.** `react-router build` counts as a heavy command and a busy build, and React Router dev
  servers are in the leftover report and the cool-down list.
- **Dev scripts started with flags are listed:** `pnpm --filter web dev`, `npm --prefix web run dev`,
  `yarn workspace web dev`.
- **Installing the plugin while a session runs** no longer blames Claude Code's shell. The notice now says to start a
  new session, and an ask mentions background mode only when the command can run in it.

## 0.3.1 (2026-12-06)

### Fixes

- **Background mode no longer sticks after a No.** The marker written when the plugin asks now holds the command it
  asked about. Only that command runs in background mode, once; the next heavy command removes the marker, so a
  command you type with `!` after answering No runs at the normal low priority.
- **Upgrading:** 0.3.0 received commits after its version was set, which `claude plugin update` does not see. If
  it says you are already at the latest version, uninstall and install again (see the README's Install section).

### Docs

- README: answering No stops the turn and Claude is not told why, with an example of what to type next.
- README: the leftover report is shown as it appears (`Stop says: ...`), the settings table lists each setting's
  title as `/plugin` shows it, and the Privacy section describes the background-mode marker.
- README: a recording of a real session (`assets/demo.gif`) replaces the top image.

## 0.3.0 (2026-12-06)

Covers any dev work on a weak machine, not only mobile: tests, checks, builds, installs, and several Claude
sessions or subagents at once.

### Changes a 0.2.0 user must know

- **The default mode is now `slow`.** Heavy commands run at low priority without a prompt. The 0.2.0 ask
  ("already running: ... Shut it down first, or allow this to run both.", for something of another group running)
  only exists in mode `ask`. In mode `slow` you are asked only under strain, or while another heavy job is busy.
  Set `mode` to `ask` to keep the 0.2.0 behaviour.
- **Mobile rules are now opt-in.** The `rule_sets` default is `core`, no longer `core,mobile`. Set `rule_sets` to
  `core,mobile` to keep them.
- **Worker caps are on by default** (`core_budget` `half`): cargo, Rust tests, pytest-xdist and turbo get at most
  half the cores through environment variables, which win over the same setting in a project's config.
- **Many more commands count as heavy:** test runners, typecheck and lint, builds and package installs, so they
  now run at low priority and can ask.
- `ask_prompt` is replaced by `mode`. `ask_prompt=false` still counts as `mode` `rules` while `mode` is not set.

### New settings

| Setting | Default | Values |
| --- | --- | --- |
| `mode` | `slow` | `slow`, `ask` (0.2.0 behaviour), `rules` (rule block and leftover report only) |
| `core_budget` | `half` | `half`, `quarter`, `all` (no caps) |
| `ask_when_busy` | `true` | `false` lets heavy jobs stack; the strain ask stays |

Changed default: `rule_sets` is `core` (was `core,mobile`).

### Added

- Low priority for heavy commands (mode `slow`): macOS `taskpolicy -c utility`; Linux `chrt -i 0`, else
  `nice -n 19`; else unchanged. Under strain you are asked, and on macOS an allowed command runs in background
  mode (`taskpolicy -b`, efficiency cores only). Works through Claude Code's session env file, which is not a
  documented interface; when it stops working you get one notice per session.
- Worker caps (`core_budget`): modes `slow` and `ask` set `CARGO_BUILD_JOBS`, `RUST_TEST_THREADS`,
  `PYTEST_XDIST_AUTO_NUM_WORKERS` and `TURBO_CONCURRENCY` (below turbo's default of 10) for Claude's commands when
  you have not set them; the rule block ends with the flags for jest, vitest, Gradle, Go and xcodebuild.
- One heavy job at a time (mode `slow`): a heavy command asks while a `job` of any group, from any Claude
  session, subagent or terminal, is busy at 25% CPU or more with its children. An idle watch-mode runner does not
  count. If you allow it, on macOS it runs in background mode.
- An ask before a subagent starts while the machine is under strain (modes `slow` and `ask`).
- Cool down lists processes by CPU use, not only by name: a "Busy now" part with the top 5 process trees at 25% CPU
  or more that no pattern matches, with CPU, memory and PID. System processes, other users' processes and Claude
  itself are marked and unnumbered, and the skill never offers to stop them; apps are marked as possibly holding
  unsaved work and are quit the normal way.
- New default `patterns.conf` groups for general dev work: `install`, `test`, `check` (typecheck and lint) and
  `build` (bundlers, compilers, monorepo task runners), across JavaScript/TypeScript, Python, Go, JVM, .NET, Ruby,
  PHP and C/C++. Running test runners, typechecks and builds are `job` lines; dev servers and watchers are listed
  in the leftover report.

### Changed

- Rule block rewritten for general dev work. `core`: tests and checks scoped to what changed, one heavy command
  at a time, no watch modes or dev servers unless asked, big merges in batches, narrow searches, and how to handle
  the plugin's low priority and `dont-fry-my-pc:` asks. `strict`: no subagents for work one session can do,
  checks once at the end, full test suite only when asked. `mobile`: tightened and opt-in.
- Command matching moved into one awk script shared by the ask hook and the low-priority code. Parts starting
  with `cat`, `ls`, `cd`, `.`, `source`, `test` and similar, and help and version calls (`-h`, `--help`,
  `--version`), are no longer matched.
- The leftover report stays by pattern; it now also lists running test runners, typechecks, builds, dev servers
  and watchers.
- README rewritten for any dev work on a weak machine, with the limits in one place.

## 0.2.0

Covers any heavy dev work on macOS and Linux, not only iOS and Android.

- Watched commands and processes are now in groups: `ios`, `android`, `docker`, `rust`, `browser`, or your own.
  A heavy command asks when something of another group is running, or a build in progress of its own group.
- New `patterns.conf` format with `cmd`, `proc` and `job` lines. Running processes are now listed there too,
  instead of being fixed in the hooks. **Breaking:** a `~/.claude/dont-fry-my-pc/patterns.conf` in the 0.1.0
  format (`ios <regex>`) is ignored line by line; copy the new default and redo your changes.
- Strain check: besides macOS throttling, the ask hook now also asks under high CPU load (1-minute load average
  per core) and memory pressure (macOS pressure level, Linux `MemAvailable`). The reason names the cause.
- Leftover report: once per session per list of running things, instead of after every turn. State is kept in
  the plugin data folder and dropped after a week.
- Rule block split into sets (`core`, `mobile`, `strict`) with general rules for builds, containers and dev
  servers.
- Seven settings (`userConfig`): `rule_block`, `rule_sets`, `ask_prompt`, `leftover_report`,
  `strain_load_per_core`, `strain_mem_level`, `strain_mem_avail_pct`.
- New skill `/dont-fry-my-pc:cooldown`: shows strain and what is running, and stops only what you pick.
- Labels from `patterns.conf` are escaped in the hooks' JSON output.
- The ask hook ignores parts of a command that only print or search text (`echo`, `grep`, `git`, ...), so a
  commit message or search that mentions a build does not ask.
- Self-check (`test/run.sh`) extended to 61 checks, including fake `/proc` for Linux.
- Manifest metadata (author, homepage, repository, license, keywords), README rewrite, CI and a bug report
  template.

## 0.1.0

First version, macOS only.

- Rule block at session start: one simulator, emulator or native build at a time.
- Ask before an iOS command while Android things run, or the other way round, and when `pmset` reports
  throttling.
- Leftover report of simulators, emulators, Gradle/Kotlin daemons and Metro/Expo servers at the end of each turn.
