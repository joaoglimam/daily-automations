---
name: URL Check Retry
date: 2026-12-16
language: Python
summary: Checks a list of URLs with retry and backoff; exits non-zero if any stays down.
---

# URL Check Retry

Python automation, 2026-12-16.

## Problem

After a deploy, someone opens each URL in a browser to see if it is up.
This script checks them all and retries temporary failures, so one slow restart is not a false alarm.

## How to run

Python 3.12, no dependencies.

```shell
python automations/url-check-retry/main.py https://example.com https://example.org
python automations/url-check-retry/main.py --file urls.txt --retries 3 --backoff 2 --timeout 10
```

- The file has one URL per line. Blank lines and lines starting with `#` are ignored.
- Network errors, timeouts, HTTP 429 and 5xx are retried. Other 4xx codes and
  invalid certificates fail at once.
- The wait doubles after each failure: 1 s, 2 s, 4 s and so on with `--backoff 1`.
- Redirects are followed, and the final status counts.
- The exit code is 0 when every URL is up, 1 when any stays down and 2 for invalid input.

Run the tests:

```shell
python -m pytest automations/url-check-retry
```

## Example output

```text
UP    1 attempt(s)  https://www.example.com  HTTP 200
UP    2 attempt(s)  https://api.example.com/health  HTTP 200
DOWN  3 attempt(s)  https://shop.example.com  HTTP 503
DOWN  1 attempt(s)  https://www.example.com/old-page  HTTP 404
```

## What it shows

- Small functions with one job each: read, validate, fetch, retry and format.
- Exceptions: which ones to catch, and turning them into a result instead of a crash.
- A retry loop with exponential backoff that separates temporary from permanent failures.
- Exit codes that let a pipeline or a scheduler react to the result.
