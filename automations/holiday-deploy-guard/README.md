---
name: Holiday Deploy Guard
date: 2026-12-24
language: Python
summary: Checks a public holidays API and blocks a deploy (exit 1) on holidays.
---

# Holiday Deploy Guard

Python automation, 2026-12-24.

## Problem

A deploy on a public holiday means fewer people to watch it and to roll it back. Teams agree
"no deploys on holidays", but nobody checks the calendar of every country before pressing the
button. This guard runs as the first step of a pipeline and stops it on a holiday.

## How to run

Python 3.12 with `requests` (pinned in `requirements-dev.txt`).

```bash
pip install -r requirements-dev.txt
python automations/holiday-deploy-guard/main.py --country BR
python automations/holiday-deploy-guard/main.py --country BR --region BR-SP --date 2026-07-09
```

- Holidays come from the free [Nager.Date](https://date.nager.at) API, one request per check.
- Only days of type "Public" block. Bank-only and optional days (for example Carnival in Brazil) do not.
- `--region` (ISO 3166-2, such as `BR-SP`) also blocks that region's holidays.
- `--date` defaults to today.
- Exit codes: 0 deploy allowed, 1 blocked by a holiday, 2 wrong arguments, 3 the API could not be
  checked. When the API is down the guard blocks by default; `--allow-on-error` lets the deploy go
  with a warning.

In a GitHub Actions job:

```yaml
- name: No deploys on public holidays
  run: python automations/holiday-deploy-guard/main.py --country BR
```

Run the tests (no network: the HTTP session is a fake):

```bash
python -m pytest automations/holiday-deploy-guard
```

## Example output

```text
$ python main.py --country BR --region BR-SP --date 2026-12-25
BLOCKED: 2026-12-25 is Christmas Day (BR-SP). Deploy on the next working day.
$ echo $?
1

$ python main.py --country BR --date 2026-12-28
OK: 2026-12-28 is not a public holiday in BR.

$ python main.py --country BR      # with no network
ERROR: could not check the holidays for BR: ... Max retries exceeded ...
$ echo $?
3
```

## What it shows

- `requests` with a timeout, `raise_for_status()` and JSON decoding.
- Failing closed: an unreachable API blocks unless the caller opts in with `--allow-on-error`.
- A frozen dataclass built from the API answer, and clear exit codes for a pipeline.
- Dependency injection: `main()` takes the HTTP session, typed with a `Protocol`.
- Tests with a fake session for answers, HTTP errors, timeouts and bad JSON, so they never use the network.
