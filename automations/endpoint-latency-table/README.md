---
name: Endpoint Latency Table
date: 2026-12-24
language: Bash
summary: Hits a list of endpoints with curl and prints status code and latency.
---

# Endpoint Latency Table

Bash automation, 2026-12-24.

## Problem

After a deploy or during an incident, the first question is "which endpoints answer, and how fast?".
Running `curl` by hand for each one gives numbers that are hard to compare. This script requests
every endpoint once and prints one aligned table, with a clear reason when a request fails.

## How to run

Bash and `curl` (Linux, WSL or Git Bash).

```bash
bash automations/endpoint-latency-table/script.sh https://api.example.com/health https://www.example.com
bash automations/endpoint-latency-table/script.sh -t 2 -f endpoints.txt
```

- One GET per URL. Redirects are not followed, so a `301` shows as `301`.
- `-t` is the timeout per request (default 5 seconds). `-f` reads URLs from a file, one per line.
- Failures say why: host name not found, connection refused, timeout, TLS error.
- Every URL is checked before the first request, so a typo stops the run before it starts.
- Exit code: 0 when every endpoint answered 2xx or 3xx, 1 otherwise, 2 for wrong usage.

Run the tests:

```bash
bats automations/endpoint-latency-table
```

## Example output

```text
$ bash script.sh https://api.example.com/health https://www.example.com/missing https://old.example.com
STATUS   LATENCY  URL
200        72 ms  https://api.example.com/health
404       172 ms  https://www.example.com/missing
ERR         -     https://old.example.com  (host name not found)
2 of 3 endpoints failed
$ echo $?
1
```

## What it shows

- `curl -w '%{http_code} %{time_total}'` with `-o /dev/null`, `--max-time` and `-sS`.
- `x=$(cmd) || rc=$?` to keep curl's exit code under `set -e`, and a `case` that turns it into words.
- `awk` for decimal maths (seconds to milliseconds), because Bash only has integers.
- Reading a URL list with `while read`, skipping comments, blank lines and Windows line endings.
- bats tests with a fake `curl` on the `PATH`, plus one test against a real local `python3 -m http.server`.
