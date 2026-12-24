---
name: SSH Config Audit
date: 2026-12-24
language: Bash
summary: Audits sshd_config against a hardening baseline and prints pass/fail per rule.
---

# SSH Config Audit

Bash automation, 2026-12-24.

## Problem

SSH is the front door of every Linux server, and its settings drift: an image with password logins
left on, a cloud-init file that re-enables them, a root login allowed "just for the migration".
Reading `sshd_config` by eye misses how sshd really reads it. This script checks the file against
a hardening baseline the way sshd does and prints one line per rule.

## How to run

Bash 4 or later and `awk` (Linux, WSL or Git Bash). No root needed to audit a readable file.

```bash
bash automations/ssh-config-audit/script.sh                       # /etc/ssh/sshd_config
bash automations/ssh-config-audit/script.sh -q ./image/sshd_config  # only the failures
```

- Baseline: `PermitRootLogin no`, `PasswordAuthentication no`, `PermitEmptyPasswords no`,
  `KbdInteractiveAuthentication no` (or the old `ChallengeResponseAuthentication`),
  `PubkeyAuthentication yes`, `X11Forwarding no`, `MaxAuthTries` at most 4, `LoginGraceTime` at most 60 seconds.
- Read like sshd: keywords in any case, `Keyword value` or `Keyword=value`, the **first** value wins,
  `Include` files are read where the line is (globs sorted), and `Match` blocks are not global settings.
- An option that is not set gets sshd's built-in default, shown as `(default)`; for example the
  default `PasswordAuthentication yes` fails.
- Exit code: 0 every rule passed, 1 at least one failed, 2 wrong usage. It fits a CI job that checks an image.
- On a running server, `sudo sshd -T` prints the effective settings and is the final word.

Run the tests:

```bash
bats automations/ssh-config-audit
```

## Example output

A stock-like config where cloud-init turned password logins back on:

```text
$ bash script.sh /etc/ssh/sshd_config
RESULT  RULE                          EXPECTED  ACTUAL
PASS    PermitRootLogin               no        no
FAIL    PasswordAuthentication        no        yes
PASS    PermitEmptyPasswords          no        no
PASS    KbdInteractiveAuthentication  no        no
PASS    PubkeyAuthentication          yes       yes
PASS    X11Forwarding                 no        no (default)
FAIL    MaxAuthTries                  <= 4      6 (default)
PASS    LoginGraceTime                <= 60     30
6 passed, 2 failed
```

## What it shows

- Parsing a real config format with `awk`: comments, case-insensitive keys, `=` or spaces, first match wins.
- Following `Include` recursively with `compgen -G` for safe globbing, and a depth limit.
- Rules as data (`Keyword|check|expected|default`) read with `IFS='|' read`, and a Bash associative array.
- Unit conversion for time values (`90`, `2m`, `1h`) and numeric checks with `(( ))`.
- bats tests for each sshd parsing rule: defaults, first value, case, `Match`, `Include`, units.
