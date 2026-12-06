# Security

## Supported versions

Only the latest release gets security fixes.

## Reporting a vulnerability

Do not open a public issue. Report it privately on GitHub: on this repository's **Security** tab, choose
**Report a vulnerability**. Say what you found, how to reproduce it, and which version, OS and shell you used.

You should get a reply within a week.

## What counts

The plugin's hooks are bash scripts that run on your machine at session start, before and after each Bash
command Claude runs, and at the end of a turn. They read the command text and local system state. They make no
network requests, and they never block a command or kill a process.

Worth reporting:

- a command, file name or `patterns.conf` line that makes a hook run something it should not;
- a hook that changes what a command does, beyond its priority and worker limits;
- anything the plugin writes outside its own data folder, or sends anywhere;
- command text kept longer or more widely than the README's Privacy section says.

A heavy command the plugin fails to slow down or ask about is a bug, not a vulnerability: use the bug report
template.
