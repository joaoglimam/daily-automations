---
name: Port Checker
date: 2026-12-20
language: Bash
summary: Checks host:port pairs with a timeout and prints an open/closed table.
---

# Port Checker

Bash automation, 2026-12-20.

## Problem

After a firewall change or a deployment, someone has to confirm that the right ports answer:
the web server on 443, the database on 5432, and so on. Testing them one by one with `telnet`
is slow, and a port that hangs blocks the whole session. This script checks a list in one run,
with a timeout for each target, and its exit code tells a pipeline whether everything is up.

## How to run

Bash 4 or later with GNU `timeout` (Linux, WSL or Git Bash). No `nc` or `telnet` needed:
Bash opens the connection itself through `/dev/tcp`.

```bash
bash automations/port-checker/script.sh web01.example.com:443 db01.example.com:5432
bash automations/port-checker/script.sh --timeout 5 --file targets.txt
```

- `--timeout` is the wait for each target in seconds, 1 to 60 (default 2).
  A target that does not answer in time counts as closed.
- `--file` reads one `HOST:PORT` per line. Blank lines and text after `#` are ignored.
  Targets from the file and from the command line can be mixed.
- Every target is validated before the first connection, so a typo fails fast.
  Hosts are names or IPv4 addresses (IPv6 is not supported).
- The exit code is 0 when every port is open, 1 when at least one is closed, and 2 for wrong options.

Run the tests:

```bash
bats automations/port-checker
```

## Example output

```text
HOST                           PORT   STATUS
web01.example.com              443    open
db01.example.com               5432   closed
```

The exit code for this run is 1.

## What it shows

- Loops over a list and functions with one job each (`valid_target`, `port_open`, `read_targets_file`).
- Exit codes as the contract with a pipeline: 0, 1 and 2 mean different things.
- `set -euo pipefail`, with the connection test inside an `if`: a closed port is a result, not a crash.
- Host and port passed as arguments to the inner `bash -c`, never pasted into the command string.
- Tests that replace `timeout` with a fake command, so open, closed and hanging ports are tested
  without a network.
