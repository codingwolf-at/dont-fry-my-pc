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
| 1 | Spike, report only: can a PreToolUse hook rewrite a Bash command before it runs? What do `nice` and macOS background mode (`taskpolicy -b`) really do on a fanless Air: slowdown, heat, effect on other apps? How do slower commands interact with Claude's command timeouts? | decides how 2 and 4 are built | not started |
| 2 | Low priority for heavy commands. Silent by default; ask only under strain. Setting for the mode: slow, ask, rules only. | "nothing left for normal usage" | not started |
| 3 | Wider heavy list in `patterns.conf`: test runners, typecheck, lint, bundlers, monorepo task runners, package installs. | tests, whole-repo checks | not started |
| 4 | Worker caps at half the cores, per tool, through each tool's own flag or environment variable. Setting: half, quarter, all. | heat, since fewer cores work | not started |
| 5 | One heavy job at a time across Claude sessions: the second one asks. Also look at asking before a subagent starts while the machine is under strain. | many Claudes at once | not started |
| 6 | Rules rewrite. Core: tests for changed files only; checks scoped to changed packages; no watch mode; big merges in batches, lockfile regenerated once at the end, no full typecheck between batches; targeted search over wide scans. Mobile becomes an optional set, off by default. | all four, at the source | not started |
| 7 | Find hogs by CPU use, not by name, in the leftover report and the cooldown skill. | watchers, indexers, unknown tools | not started |
| 8 | README leads with any dev work on a weak machine; changelog; version 0.3.0; fresh-install test as done for 0.2.0. | release | not started |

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
