---
name: Cron Installer
date: 2026-12-24
language: Bash
summary: Adds or updates a cron entry without creating duplicates.
---

# Cron Installer

Bash automation, 2026-12-24.

## Problem

Install scripts often add a cron job with `(crontab -l; echo "...") | crontab -`. Run that twice
and the job runs twice; change the schedule and the old line stays. This script owns one line per
id: it adds it, updates it in place, removes it, and changes nothing when it already matches.

## How to run

Bash and `crontab` (Linux or macOS).

```bash
bash automations/cron-installer/script.sh -i backup -s "30 2 * * *" -c "/usr/local/bin/backup.sh --quiet"
bash automations/cron-installer/script.sh -i backup -s "15 3 * * *" -c "/usr/local/bin/backup.sh --quiet" -n
bash automations/cron-installer/script.sh -l
bash automations/cron-installer/script.sh -i backup -r
```

- Each managed line ends with `# managed:<id>`. The id is matched exactly, so `backup` never touches `backup2`.
- Lines without a marker (other jobs, `MAILTO=`, comments) are kept as they are.
- Results: `added`, `updated`, `unchanged`, `removed` or `absent`. The table is only installed
  when something changed, so a second run with the same values is a no-op.
- `-n` prints the result and the new table without installing it.
- The schedule is checked first: five fields, or `@reboot`, `@hourly`, `@daily`, `@weekly`, `@monthly`, `@yearly`.
- Exit codes: 0 success, 1 `crontab` failed, 2 wrong usage.

Run the tests (they use a fake `crontab`, so the real one is never touched):

```bash
bats automations/cron-installer
```

## Example output

```text
$ bash script.sh -i backup -s "30 2 * * *" -c "/usr/local/bin/backup.sh --quiet"
added: backup
$ bash script.sh -i backup -s "30 2 * * *" -c "/usr/local/bin/backup.sh --quiet"
unchanged: backup
$ bash script.sh -i backup -s "15 3 * * *" -c "/usr/local/bin/backup.sh --quiet"
updated: backup
$ bash script.sh -l
backup   15 3 * * * /usr/local/bin/backup.sh --quiet
report   @daily /opt/report.sh
```

## What it shows

- Idempotent edits: find the current line, compare, and change the table only when needed.
- A marker comment as a stable key, matched at the end of the line with `awk` instead of a loose `grep`.
- `crontab -l` and `crontab FILE`, with "no crontab yet" treated as an empty table.
- `getopts` with several modes (add, remove, list, dry run) and checks that reject mixed options.
- bats tests with a fake `crontab` on the `PATH` that counts installs, to prove the second run is a no-op.
