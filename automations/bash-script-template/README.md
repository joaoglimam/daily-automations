---
name: Bash Script Template
date: 2026-12-24
language: Bash
summary: Production-ready script template with usage, getopts, logging, trap and cleanup.
---

# Bash Script Template

Bash automation, 2026-12-24.

## Problem

Quick scripts tend to grow into tools other people depend on, without the parts that make them
safe: help text, option checks, logs that say what happened, and cleanup when something fails or
someone presses Ctrl+C. This template has that frame ready, around a small example job.

## How to run

Bash 4 or later (Linux, WSL or Git Bash).

```bash
bash automations/bash-script-template/script.sh hosts.txt notes.txt
bash automations/bash-script-template/script.sh -v -o report.tsv hosts.txt
bash automations/bash-script-template/script.sh -n -o report.tsv hosts.txt   # dry run
```

- The example job counts the lines of each file. To start a new script, copy this one and replace
  `count_lines()` and the end of `main()`.
- `-o FILE` writes the report; `-n` builds it but does not write; `-v` adds DEBUG logs; `-h` shows the help.
- Logs go to standard error with a UTC timestamp and level, so standard output stays clean for pipes.
- Exit codes: 0 success, 1 failure, 2 wrong usage, 130 after Ctrl+C, 143 after `kill`.

Run the tests:

```bash
bats automations/bash-script-template
```

## Example output

`hosts.txt` has three fake host names:

```text
$ bash script.sh -v -o report.tsv hosts.txt
2026-12-24T19:47:02Z [DEBUG] script.sh: work folder /tmp/script.sh.y9IHWE
2026-12-24T19:47:02Z [INFO] script.sh: counting lines in 1 file(s)
2026-12-24T19:47:02Z [INFO] script.sh: wrote report.tsv
2026-12-24T19:47:02Z [DEBUG] script.sh: removed work folder /tmp/script.sh.y9IHWE
```

When a command fails, the ERR trap says where, and the EXIT trap still cleans up:

```text
$ bash script.sh -o missing/report.tsv hosts.txt
2026-12-24T19:47:02Z [INFO] script.sh: counting lines in 1 file(s)
mv: cannot move '/tmp/script.sh.ulI3lK/report.tsv' to 'missing/report.tsv': No such file or directory
2026-12-24T19:47:02Z [ERROR] script.sh: line 115: 'mv -- "$report" "$output"' failed with exit code 1
```

## What it shows

- `set -Eeuo pipefail`, and why `x=$(cmd)` keeps a failure that `printf "$(cmd)"` would hide.
- `getopts` with a leading `:` to report unknown options and missing values itself.
- A `log()` function with levels and UTC timestamps on standard error.
- Traps: `EXIT` for cleanup on every path, `ERR` with `$LINENO` and `$BASH_COMMAND`, `INT`/`TERM` exit codes.
- A private `mktemp -d` work folder and an atomic `mv` to publish the result.
- bats tests that check the logs, the dry run, the cleanup after an error and after `SIGTERM`.
