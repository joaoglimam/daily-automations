---
name: YAML Config Merge
date: 2026-12-20
language: Python
summary: Deep-merges a base YAML config with an environment override and prints the result.
---

# YAML Config Merge

Python automation, 2026-12-20.

## Problem

Most services keep one base config and a small file per environment with only the differences.
Before a deployment someone has to know the final values, and merging by eye misses nested keys:
the prod file changes `database.pool.max`, but `database.pool.min` must still come from the base.
This script prints the exact config each environment will get.

## How to run

Python 3.12 with PyYAML (pinned in `requirements-dev.txt`).

```bash
python automations/yaml-config-merge/main.py base.yml prod.yml
python automations/yaml-config-merge/main.py base.yml prod.yml local.yml --output merged.yml
```

- Overrides are applied left to right: the last file wins.
- Two mappings under the same key are merged key by key, at any depth.
- Lists, strings and numbers are replaced, never combined.
- A key set to `~` (null) in an override is removed from the result.
- The output keeps the key order of the base file.
- A missing file, invalid YAML or a file whose top level is not a mapping exits with code 2.

Run the tests:

```bash
python -m pytest automations/yaml-config-merge
```

## Example output

`base.yml` and `prod.yml` (fake values):

```yaml
# base.yml
app:
  name: shop-api
  port: 8080
  features: [login, search]
database:
  host: db.dev.example.com
  pool: {min: 2, max: 10}
log_level: debug

# prod.yml
database:
  host: db.prod.example.com
  pool: {max: 50}
app:
  features: [login]
log_level: ~
```

`python main.py base.yml prod.yml`:

```yaml
app:
  name: shop-api
  port: 8080
  features:
  - login
database:
  host: db.prod.example.com
  pool:
    min: 2
    max: 50
```

## What it shows

- Recursion: `deep_merge` calls itself for nested mappings, at any depth.
- Dicts and type checks (`isinstance`) to decide between merge, replace and remove.
- A pure function: the inputs are never changed, which a test proves.
- `functools.reduce` to apply any number of overrides in order.
- PyYAML with `safe_load` (no code from the file runs) and clear errors through `argparse`.
