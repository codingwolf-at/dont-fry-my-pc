# Plan for 0.3.0

Written 2026-12-06. Status of each step is in the table below; update it as steps land.

## Why

0.2.0 answers one question: "is a different kind of heavy thing already running?" That fits the
simulator-versus-emulator case and little else. The cases that actually hurt a weak machine are wider:

- Claude runs the whole test suite, or many suites in parallel, when a few files would do.
- Typecheck, lint or build across the entire monorepo after a small change.
- Several Claude sessions or subagents each running heavy commands at once.
- Big git and file work: merges with thousands of files, wide searches, watchers and indexers left running.

Goal for 0.3.0: heavy work from Claude never takes the whole machine, for any kind of dev work, not only
mobile apps.

## Decisions (owner, 2026-12-06)

- **Default action on a heavy command:** slow it down silently (low priority). Ask only when the machine is
  already under strain. Keep settings to switch to "ask every time" or "rules only".
- **Budget:** about half the cores by default (low priority plus worker caps). Settings for a quarter and for all.
- **Second heavy job from another session or subagent:** ask, naming what is already running.
- **All four pains above are in scope.**
- Not in scope: tuning the user's git settings, temperature sensors, killing anything automatically, Windows.

## Design: three layers

1. **Rules** make Claude do less work (scoped tests, scoped checks).
2. **Throttle** makes unavoidable heavy work polite (low priority, half the cores).
3. **Ask** only for real conflicts (machine under strain, a second heavy job).

## Steps

One step per session, one commit per step, in this order.

| # | Step | Solves | Status |
|---|---|---|---|
| 1 | Spike, report only: can a PreToolUse hook rewrite a Bash command before it runs? What do `nice` and macOS background mode (`taskpolicy -b`) really do on a fanless Air: slowdown, heat, effect on other apps? How do slower commands interact with Claude's command timeouts? | decides how 2 and 4 are built | done |
| 2 | Low priority for heavy commands. Silent by default; ask only under strain. Setting for the mode: slow, ask, rules only. | "nothing left for normal usage" | done (setting `mode`) |
| 3 | Wider heavy list in `patterns.conf`: test runners, typecheck, lint, bundlers, monorepo task runners, package installs. | tests, whole-repo checks | done (groups `install`, `test`, `check`, `build`) |
| 4 | Worker caps at half the cores, per tool, through each tool's own flag or environment variable. Setting: half, quarter, all. | heat, since fewer cores work | done (setting `core_budget`) |
| 5 | One heavy job at a time across Claude sessions: the second one asks. Also look at asking before a subagent starts while the machine is under strain. | many Claudes at once | done (setting `ask_when_busy`) |
| 6 | Rules rewrite. Core: tests for changed files only; checks scoped to changed packages; no watch mode; big merges in batches, lockfile regenerated once at the end, no full typecheck between batches; targeted search over wide scans. Mobile becomes an optional set, off by default. | all four, at the source | done (`rule_sets` default `core`) |
| 7 | Find hogs by CPU use, not by name, in the leftover report and the cooldown skill. | watchers, indexers, unknown tools | done (cooldown only; leftover report unchanged, see below) |
| 8 | README leads with any dev work on a weak machine; changelog; version 0.3.0; fresh-install test as done for 0.2.0. | release | done: documentation (README, CHANGELOG, manifests 0.3.0, hero image) and fresh-install test, see checklist below |

## Fresh-install test (second half of step 8)

Done. Outcome: the upgrade and 15 of 17 items passed; item 16 passed except the README's leftover example (labels in
the wrong order, since fixed); item 17 (Linux on real hardware, a real broken-route notice) could not be checked.

Run after the owner has committed and pushed the 0.3.0 documents, since the install pulls from GitHub. Nothing below
has been seen working from a real install; step 2 checked low priority only with `--plugin-dir` and `claude -p`,
and in `-p` an ask is a denial, so every ask needs an interactive session. Keep load low: one busy process at a
time, under a minute, and stop every fake process at the end.

- [x] Upgrade from the installed 0.2.0 (`claude plugin marketplace update`, then update or reinstall): version
      0.3.0 shown, existing settings kept, the three new settings listed as not set, `ask_prompt` still honoured
      while `mode` is unset.
- [x] Fresh install with the one-step command: 10 settings, titles and descriptions read correctly in
      `/plugin configure` and `/config`.
- [x] Rule block: default is `core` only, ends with the worker cap line with the right N (4 on 8 cores);
      `rule_sets` `core,mobile` adds the mobile rules; `core_budget` `all` drops the cap line.
- [x] Session env file (`~/.claude/session-env/<session>/`) holds the cap export line and the clamp line, once
      each, after resume, `/clear` and compact.
- [x] Low priority on a real heavy command (for example `npm test` or `pytest` in a tiny project): priority 20
      (`taskpolicy -c utility`) inside the command, a light command stays at 31; exit code and `cd` kept.
- [x] No false "low priority is not being applied" notice after `--resume` and after `/clear` (a new session id
      while the env file may still carry the old state path).
- [x] Worker cap variables in Claude's Bash: `CARGO_BUILD_JOBS`, `RUST_TEST_THREADS`,
      `PYTEST_XDIST_AUTO_NUM_WORKERS`, `TURBO_CONCURRENCY` equal N; a value set by the user wins; `quarter` and
      `all` change or drop them; mode `rules` sets none.
- [x] Claude follows the rule line: a jest or vitest run gets `--maxWorkers=N`.
- [x] Busy-job ask: a fake busy job (one process named like a `job` line, about one core, under a minute) makes a
      heavy command ask with "already running: ..."; an idle one (watch mode) does not; `ask_when_busy` `false`
      stops the ask.
- [x] Strain ask followed by background mode: with `strain_load_per_core` `0.1`, a heavy command asks; after
      Allow it runs in background mode (priority 4); the next heavy command without strain is back at 20.
- [x] Subagent ask: with `strain_load_per_core` `0.1`, starting a subagent asks; without strain it does not;
      mode `rules` never asks.
- [x] Mode `ask`: the 0.2.0 ask with a fake emulator running; heavy commands not at low priority.
- [x] Mode `rules`: no asks, no env file lines; the leftover report still works.
- [x] Leftover report with the new labels (a fake Vite dev server, then a fake test runner).
- [x] Cool down: the status lists a harmless busy process under "Busy now" with a number; Claude asks before
      stopping it, stops only that one with `kill -INT`, and the re-run no longer shows it; "-" lines are never
      offered.
- [x] The README's example messages match what the hooks print.
- [ ] Not possible here: Linux on real hardware, the broken-route notice from a real Claude Code break.

## Spike findings (step 1, measured 2026-12-06)

Measured on a 4 P + 4 E core MacBook Air, macOS 27, Claude Code 2.1.332. Linux points are from documentation only.

- **Rewriting the command in PreToolUse (`updatedInput`) does not work for us.** Permission rules are checked
  against the rewritten command, so a user's allow rules stop matching: every heavy command prompts, or the hook
  must return `allow` and bypass the user's permissions. A hook that prints invalid JSON fails open.
- **Working route: the session env file.** A SessionStart hook gets `CLAUDE_ENV_FILE`; Claude Code puts that
  file's text into the shell string of every Bash command, before the command, for foreground and background
  runs and for subagents' commands. The shell string looks like
  `source <snapshot> ... && <env file text>\n: && ... && eval '<command>' < /dev/null && pwd -P >| <cwd file>`,
  run with `zsh -c` or `bash -c`; the shell sees it as `$ZSH_EXECUTION_STRING` or `$BASH_EXECUTION_STRING`.
  Code there can re-run the same string under a priority tool with `exec` (same PID, so Claude's timeout and stop
  still reach it; exit code kept; the working directory is recorded as usual). Undocumented: may break in an
  update. Step 2 detects a break and tells the user.
- **Priority tools on macOS:** `nice -n 10` barely helps. `taskpolicy -c utility` keeps other apps fully
  responsive at no cost in run time, but does not cut heat when nothing else runs. `taskpolicy -b` (or
  `-c background`) runs on efficiency cores only: 3.7x slower for one worker, 8x for eight; should cut heat
  (no sensor readable without sudo). All are inherited by children. `-c` applies only at process start; `-b` and
  `renice` can be applied to a running process with `-p`.
- **Linux (docs only):** `chrt -i 0` (SCHED_IDLE, runs only when the CPU is otherwise idle), `nice -n 19`,
  `ionice -c 3`; a hard cap needs `systemd-run --user --scope -p CPUQuota=...` with a delegated cpu controller.
- **Timeouts:** Bash default 120 s (`BASH_DEFAULT_TIMEOUT_MS`), max 600 s. On timeout a foreground command is
  moved to the background, not killed, so a slowed command is not lost, but Claude gets a background notice
  instead of output.
- **Subagents:** a PreToolUse hook with matcher `Agent` fires before a subagent starts and can ask or deny
  (SubagentStart cannot block).
- **Worker caps:** `MAKEFLAGS=-j3` from the environment is honoured by make; `UV_THREADPOOL_SIZE` does not change
  `os.availableParallelism()`. Each tool's flag still needs checking (step 4).

## Step 7 decision: hogs by CPU in the leftover report (2026-12-06)

Not added. Measured on macOS: a command Claude runs with `run_in_background` stays a child of the `claude`
process, but anything sent to the background inside a command (`&`, `nohup`) or a self-daemonizing tool is
reparented to PID 1 as soon as its shell exits (a test `sleep` started with `&` showed ppid 1 right away). Linux
does the same (init or a subreaper). So ancestry only finds what Claude Code already tracks itself, and misses the
orphans that are the real leftovers. Without it an unlisted hog can't be told from an app the user is using, and
Linux `ps` gives only a lifetime CPU average, so "stayed busy" needs state across turns. Either way the report
would fire turn after turn. Hogs by CPU are shown only on demand, in the cool-down status.

## Known limits and risks

- Low priority alone does not cool an idle machine: it only yields when other apps want the CPU. Worker caps
  and macOS background mode are what reduce heat.
- Slower commands may hit Claude's command timeouts. Step 1 should measure by how much.
- The plugin cannot throttle Claude's own file reads and searches. For big git and file work the rules are the
  only lever, so that pain gets the weakest fix.
- If step 1 finds that a hook cannot rewrite commands: fall back to a small wrapper script that the rules tell
  Claude to use, with the hook asking when a heavy command skips it.

## Not verified when this was written

- That a hook can rewrite a command before it runs.
- The worker-cap flag or variable for each tool (jest, vitest, pytest, cargo, make, turbo, nx and others); each
  needs checking against its documentation.

## State of the repository when this was written

- 0.2.0 is on `main`, pushed, CI green on macOS and Ubuntu, repository still private.
- Still open from 0.2.0, for the owner: check the interactive screens (settings prompt at install, permission
  prompt, `/plugin configure`, desktop app plugin browser), record the demo GIF, tag `v0.2.0`, make the
  repository public.
