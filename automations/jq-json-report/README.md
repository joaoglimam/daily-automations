---
name: jq JSON Report
date: 2026-12-20
language: Bash
summary: Turns a JSON array into a readable summary table using jq.
---

# jq JSON Report

Bash automation, 2026-12-20.

## Problem

APIs and CLIs (cloud consoles, inventory tools, `kubectl -o json`) answer with long JSON arrays.
Reading them raw to answer "which servers are in prod?" or "how many per environment?" is slow
and easy to get wrong. This script turns the array into an aligned table, or a count per value,
so it can go straight into a terminal, a ticket or a chat message.

## How to run

Bash with `jq` 1.6 or later and `awk` (Linux, WSL or Git Bash with jq installed).

```bash
bash automations/jq-json-report/script.sh servers.json
bash automations/jq-json-report/script.sh --fields name,cpu --sort cpu servers.json
curl -s https://api.example.com/servers | bash automations/jq-json-report/script.sh --count-by env
```

- The input is a JSON array of objects, from a file or standard input.
- `--fields` picks the columns and their order. Without it, the keys of the first item are used.
- `--sort` sorts the rows by one field. `--count-by` prints a count per value instead of the rows.
- Missing and null values show as `-`. Lists and objects show as compact JSON.
- The exit code is 0 on success and 2 for wrong options or input that is not an array of objects.

Run the tests:

```bash
bats automations/jq-json-report
```

## Example output

`servers.json` (fake data):

```json
[
  {"name": "web01", "env": "prod", "cpu": 4, "tags": ["web"]},
  {"name": "db01", "env": "prod", "cpu": 16, "tags": ["db", "backup"]},
  {"name": "web02", "env": "dev", "cpu": 2, "owner": null}
]
```

`script.sh servers.json`:

```text
NAME   ENV   CPU  TAGS
web01  prod  4    ["web"]
db01   prod  16   ["db","backup"]
web02  dev   2    -
```

`script.sh --count-by env servers.json`:

```text
ENV   COUNT
prod  2
dev   1
```

## What it shows

- Pipes: jq turns JSON into tab-separated lines, awk turns those lines into aligned columns.
- jq: `keys_unsorted`, `sort_by`, `group_by`, a small `def` helper and `@tsv` for safe output.
- Values passed to jq with `--arg`, never pasted into the jq program.
- Text formatting in awk: two passes over the table to find each column's width.
- `set -euo pipefail`, input checks with clear errors, and exit codes a pipeline can trust.
