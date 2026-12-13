---
name: Log Level Counter
date: 2026-12-13
language: Python
summary: Counts log lines by level (INFO/WARN/ERROR) in a log file and prints a summary.
---

# Log Level Counter

Python automation, 2026-12-13.

## Problem

When something breaks, the first question is how many errors and warnings the log has.
This script answers it without opening a large file in an editor.

## How to run

Python 3.12, no dependencies.

```shell
python automations/log-level-counter/main.py app.log
```

- The first level in a line counts: `INFO Recovered from ERROR` is an `INFO` line.
- `WARNING` counts as `WARN`. Levels must be uppercase.
- Lines without a level, such as stack traces, are ignored.
- The exit code is 0 on success and 2 when the file cannot be read.

Run the tests:

```shell
python -m pytest automations/log-level-counter
```

## Example output

For this `app.log`:

```text
2026-01-05 10:00:00 INFO Service started
2026-01-05 10:00:01 WARN Disk usage at 81%
2026-01-05 10:00:02 INFO Retrying api.example.com
2026-01-05 10:00:03 ERROR Connection refused
```

```text
INFO   2
WARN   1
ERROR  1
```

## What it shows

- A command-line interface with `argparse` and meaningful exit codes.
- Reading a file line by line, so large logs do not fill the memory.
- Counting with a dictionary and matching text with a regular expression.
- Small functions that are easy to test without touching the disk.
