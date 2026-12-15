---
name: Folder Backup Rotate
date: 2026-12-15
language: Bash
summary: Creates a timestamped tar.gz of a folder and keeps only the last N backups.
---

# Folder Backup Rotate

Bash automation, 2026-12-15.

## Problem

Manual backups of a configuration folder are easy to forget, and the old copies fill the disk.
This script creates the backup and removes the oldest ones in a single step.

## How to run

Bash 4 or later with GNU tar and coreutils (Linux, WSL or Git Bash).

```bash
bash automations/folder-backup-rotate/script.sh --source ./example-app --dest ./backups --keep 3
```

- `--keep` defaults to 7.
- The timestamp is in UTC, so a clock change never puts the backups out of order.
- Old backups are deleted only after the new one is complete.
- Only files named `<folder>-YYYYMMDD-HHMMSS.tar.gz` are deleted. Other files in the destination are safe.
- Two source folders with the same name need different destinations.
- The exit code is 0 on success, 1 when the backup fails, and 2 for wrong options.

Run the tests:

```bash
bats automations/folder-backup-rotate
```

## Example output

With three older backups in the destination and `--keep 3`:

```text
CREATED  example-app-20261215-020000.tar.gz
DELETED  example-app-20261212-020000.tar.gz
```

## What it shows

- Variables, arguments with defaults, and validation before anything changes.
- Quoting that handles spaces in folder names.
- Writing to a temporary name first, so a failed `tar` never looks like a good backup.
- Tests that replace `tar` with a fake command to check the failure path.
