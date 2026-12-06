# Changelog

## Unreleased

- Cool down lists hogs by CPU use, not only by name: a "Busy now" part with the top 5 processes at 25% CPU or
  more that no pattern matches, grouped by name, with CPU, memory and PID. System processes, other users'
  processes and Claude itself are marked and unnumbered, and the skill never offers to stop them; apps are marked
  as possibly holding unsaved work and are quit the normal way. The leftover report stays by pattern.
- New setting `mode`, default `slow`: a heavy command runs at low priority without a prompt (macOS
  `taskpolicy -c utility`; Linux `chrt -i 0`, else `nice -n 19`). Under strain you are asked, and an allowed
  command runs in background mode (`taskpolicy -b`). `ask` keeps the 0.2.0 behaviour, `rules` keeps only the rule
  block. Works through Claude Code's session env file; when that stops working you get one notice per session.
- New setting `core_budget`, default `half`: worker caps at half the cores (or `quarter`, or `all` for none).
  Modes `slow` and `ask` set `CARGO_BUILD_JOBS`, `RUST_TEST_THREADS`,
  `PYTEST_XDIST_AUTO_NUM_WORKERS` and `TURBO_CONCURRENCY` for Claude's commands when you have not set them; the
  rule block tells Claude the flags for jest, vitest, Gradle, Go and xcodebuild.
- One heavy job at a time: in mode `slow`, a heavy command asks while another heavy job (a `job` line of any
  group, from any Claude session, subagent or terminal) is busy at 25% CPU or more with its children; an idle
  watch-mode runner does not count. New setting `ask_when_busy` (default on) turns it off. A subagent start asks
  while the machine is under strain, in modes `slow` and `ask`.
- Rule block rewritten for general dev work. `core` now covers tests and checks scoped to what changed, one heavy
  command at a time, no watch modes or dev servers unless asked, big merges in batches, narrow searches, and how to
  handle the hooks' low priority and `dont-fry-my-pc:` refusals. `strict` is stronger (no subagents for work one
  session can do, checks once at the end).
- **Mobile rules are now opt-in:** the `rule_sets` default is `core`, no longer `core,mobile`. Set `rule_sets` to
  `core,mobile` to keep them.
- `ask_prompt` is replaced by `mode`: `ask_prompt=false` still counts as `mode` `rules` while `mode` is not set.
- Command matching moved into one awk script shared by the ask hook and the low-priority code.
- Wider default `patterns.conf` for general dev work: new groups `install`, `test`, `check` (typecheck and lint)
  and `build` (bundlers, compilers, monorepo task runners) across JavaScript/TypeScript, Python, Go, JVM, .NET,
  Ruby, PHP and C/C++; running test runners, typechecks and builds are listed, and dev servers and watchers are
  listed in the leftover report. Help and version calls and parts starting with `cat`, `ls`, `cd` and similar are
  no longer matched.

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
