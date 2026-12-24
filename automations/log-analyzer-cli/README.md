---
name: Log Analyzer CLI
date: 2026-12-24
language: Python
summary: CLI with subcommands that shows top errors and an error-rate timeline from logs.
---

# Log Analyzer CLI

Python automation, 2026-12-24.

## Problem

During an incident the first questions are "which error is it?" and "when did it start?".
Scrolling a log or chaining `grep | sort | uniq -c` answers them slowly, and errors that only
differ in a number (an id, a duration) are counted apart. This CLI answers both questions in one command.

## How to run

Python 3.12, standard library only.

```bash
python automations/log-analyzer-cli/main.py top app.log
python automations/log-analyzer-cli/main.py top app.log --level warn --limit 5
python automations/log-analyzer-cli/main.py timeline app.log --every minute
journalctl -u myapp -o cat | python automations/log-analyzer-cli/main.py top -
```

- Lines look like `2026-12-24 10:00:05 ERROR message` (an ISO `T`, milliseconds and `Z` are accepted).
  Lines without a timestamp and level are skipped and counted in a warning on standard error.
- `top` groups messages after replacing numbers with `<n>`. `--level` defaults to `ERROR`, `--limit` to 10.
- `timeline` counts all entries and the `ERROR`/`CRITICAL` ones per hour (default) or per minute.
  Each `#` is 10% errors.
- `-` reads standard input. The exit code is 0 on success and 2 for wrong arguments or an unreadable file.

Run the tests:

```bash
python -m pytest automations/log-analyzer-cli
```

## Example output

`app.log` (fake data):

```text
2026-12-24 10:00:01 INFO  Request done in 120 ms
2026-12-24 10:00:05 ERROR Timeout after 30 s calling db-01.example.com
2026-12-24 10:00:09 ERROR Timeout after 45 s calling db-01.example.com
2026-12-24 10:05:00 WARN  Slow response: 900 ms
2026-12-24T10:59:59Z ERROR Payment 1042 failed: card declined
2026-12-24 11:00:00 INFO  Request done in 80 ms
2026-12-24 11:30:00 ERROR Timeout after 30 s calling db-01.example.com
this line has no timestamp
2026-12-24 11:45:00 INFO  Request done in 95 ms
```

```text
$ python main.py top app.log
warning: skipped 1 line(s) without a timestamp and level
COUNT  MESSAGE
    3  Timeout after <n> s calling db-<n>.example.com
    1  Payment <n> failed: card declined

$ python main.py timeline app.log
warning: skipped 1 line(s) without a timestamp and level
PERIOD            TOTAL  ERRORS   RATE
2026-12-24 10:00      5       3  60.0%  ######
2026-12-24 11:00      3       1  33.3%  ###
```

## What it shows

- CLI design with `argparse` subcommands (`top`, `timeline`), each with its own options and help.
- Input from a file or `-` for standard input, so it fits in a pipeline; warnings go to standard error.
- A regex with named groups, a frozen dataclass and `collections.Counter`.
- Normalizing messages so variants of the same error are counted together.
- pytest fixtures (`tmp_path`, `capsys`, `monkeypatch`) and `parametrize` for the bad-argument cases.
