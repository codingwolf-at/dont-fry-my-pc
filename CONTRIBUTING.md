# Contributing

Thanks for helping keep laptops cool.

## Reporting a bug

Use the [bug report form](https://github.com/codingwolf-at/dont-fry-my-pc/issues/new/choose). Include your OS,
`claude --version`, the command that asked (or didn't), and the output of:

```bash
bash skills/cooldown/status.sh
```

## Adding a watched command or process

Most contributions are a line in [patterns.conf](patterns.conf). See
[Change the watched commands](README.md#change-the-watched-commands) for the format.

- A `cmd` line should match the command that starts the heavy thing, not commands that only mention it.
- A `proc` or `job` regex is matched against full process command lines with `pgrep -f`. Check it with
  `pgrep -fl '<regex>'` while the thing runs, and make sure it matches nothing when it doesn't.
- Add a check to [test/run.sh](test/run.sh) for each new line.

## Changing the hooks

The hooks are plain bash with no build step. They must run on macOS's bash 3.2 and on Linux.

- Keep them cheap: `pgrep`, `ps`, `sysctl`, `pmset`, `getconf` and `/proc` to read the machine's state, and
  `taskpolicy`, `chrt` or `nice` to lower a command's priority. Never call `simctl`, `adb` or `docker`, which can
  wake a service.
- Never block a command and never kill a process from a hook.
- Every published change bumps the version in `.claude-plugin/plugin.json`: `claude plugin update` compares
  version strings and ignores new commits with the same version.

Before opening a pull request:

```bash
bash test/run.sh
```

```bash
shellcheck -x --severity=warning hooks/*.sh skills/cooldown/status.sh test/run.sh
```

To try your copy in a real session without installing it:

```bash
claude --plugin-dir /path/to/dont-fry-my-pc
```

## Good first issues

- Windows support (PowerShell hooks, or WSL notes).
- More build tools in `patterns.conf`, such as Flutter with an explicit platform, or Unity.
- A temperature check on Linux.
