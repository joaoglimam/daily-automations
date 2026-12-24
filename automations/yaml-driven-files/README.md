---
name: YAML Driven Files
date: 2026-12-24
language: Terraform
summary: Reads a YAML file with yamldecode and creates one env file per service with for_each.
---

# YAML Driven Files

Terraform automation, 2026-12-24.

## Problem

Settings for several services often live in one YAML file, while each service wants its own
`.env` file. Copying the values by hand drifts over time. This configuration reads the YAML,
checks it, and writes one file per service, so the YAML stays the only place to edit.

## How to run

Terraform 1.7 or later. No cloud account is needed.

```shell
terraform -chdir=automations/yaml-driven-files init
terraform -chdir=automations/yaml-driven-files apply
```

- `config_path` defaults to `services.yaml` in this folder (fake services).
- `output_dir` defaults to `generated`. Git ignores that folder.
- Each service is a map of settings: snake_case names with plain values (text, number or true/false).
  The plan stops with a clear message for a missing file, invalid YAML, bad names or nested values.
- Remove a service from the YAML and apply again: only that file is deleted.

Run the tests:

```shell
terraform -chdir=automations/yaml-driven-files test
```

## Example output

`services.yaml`:

```yaml
services:
  api:
    port: 8080
    log_level: info
    debug: false
  worker:
    queue: jobs
    replicas: 2
```

`generated/api.env` after `apply`:

```text
# Managed by Terraform from services.yaml.
DEBUG=false
LOG_LEVEL=info
PORT=8080
```

Outputs:

```text
file_paths = {
  "api" = "generated/api.env"
  "worker" = "generated/worker.env"
}
service_count = 2
```

## What it shows

- `yamldecode(file(...))` to read structured data into Terraform.
- `for_each` over a map: one resource instance per service, keyed by name, not by position.
- Locals with nested `for` expressions that turn settings into file content.
- Variable validation that inspects the file itself, with `try()` and `can()` for safe checks.
- Tests with small YAML fixtures for the valid case and each kind of bad input.
