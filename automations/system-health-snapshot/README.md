---
name: System Health Snapshot
date: 2026-12-24
language: Python
summary: Captures CPU, memory and disk usage into a JSON snapshot.
---

# System Health Snapshot

Python automation, 2026-12-24.

## Problem

When a server is slow, the first minutes go into running `top`, `free` and `df` and copying the
numbers into a ticket. Each person copies different numbers, in a different format. This script
takes one snapshot in one JSON format, on Linux, Windows or macOS, with warnings for values over a limit.

## How to run

Python 3.12 with `psutil` (pinned in `requirements-dev.txt`).

```bash
pip install -r requirements-dev.txt
python automations/system-health-snapshot/main.py
python automations/system-health-snapshot/main.py --output snapshots/web01.json --disk-limit 80 --fail-on-warning
```

- The snapshot has the host name, a UTC timestamp, CPU (percent over `--interval` seconds,
  logical cores, load average), memory and every readable disk.
- Warnings go to standard error for CPU, memory or a disk over its limit (defaults 90%, 90%, 85%).
- Without `--output` the JSON goes to standard output, so it can be piped to `jq` or a log shipper.
- Exit code: 0, or 1 with `--fail-on-warning` when there is a warning; 2 for wrong arguments.
  A cron job or scheduled task can run it every few minutes and alert on exit code 1.

Run the tests (no real machine readings: psutil is replaced by a fake):

```bash
python -m pytest automations/system-health-snapshot
```

## Example output

```text
$ python main.py --disk-limit 80
{
  "host": "web01.example.com",
  "taken_at": "2026-12-24T10:30:00+00:00",
  "cpu": { "percent": 12.5, "logical_cores": 8, "load_average": [0.5, 0.75, 1.0] },
  "memory": { "total_gb": 16.0, "used_gb": 6.4, "percent": 40.0 },
  "disks": [
    { "mount": "/", "total_gb": 100.0, "used_gb": 88.0, "percent": 88.0 },
    { "mount": "/data", "total_gb": 500.0, "used_gb": 100.0, "percent": 20.0 }
  ],
  "warnings": ["disk / at 88.0% (limit 80%)"]
}
WARNING: disk / at 88.0% (limit 80%)
```

(Shortened: the real output puts each value on its own line.)

## What it shows

- `psutil` for portable system metrics: `cpu_percent`, `cpu_count`, `getloadavg`, `virtual_memory`,
  `disk_partitions`, `disk_usage`.
- Frozen dataclasses for the snapshot, and `dataclasses.asdict` to turn it into JSON.
- Skipping disks that cannot be read (`OSError`) instead of crashing.
- `argparse` with custom type checks for percentages and seconds.
- Dependency injection: `take_snapshot()` takes the psutil module, so tests pass a fake with fixed values.
