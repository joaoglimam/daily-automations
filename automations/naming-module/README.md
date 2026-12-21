---
name: Naming Module
date: 2026-12-20
language: Terraform
summary: Reusable module that builds consistent resource names (prefix-env-random) with input validation.
---

# Naming Module

Terraform automation, 2026-12-20.

## Problem

When every engineer names resources by hand, the same environment ends up with `web-prod`,
`prd-web01` and `WebProduction`. Searching, cost reports and cleanup all get harder. This module
builds every name from the same parts, rejects bad input, and gives each deployment one shared
random suffix so names do not collide.

## How to run

Terraform 1.7 or later. No cloud account is needed: the random provider only writes to the state.

```shell
terraform -chdir=automations/naming-module init
terraform -chdir=automations/naming-module apply -var-file=example.tfvars
```

As a module in another configuration:

```hcl
module "naming" {
  source      = "../naming-module"
  prefix      = "acme"
  environment = "prod"
  components  = ["web", "db"]
}

# module.naming.names["web"] -> "acme-prod-web-x7k2"
```

- `prefix`: 2 to 10 lowercase letters or digits, starting with a letter.
- `environment`: `dev`, `test` or `prod`.
- `components`: unique, 1 to 12 lowercase letters or digits each.
- `suffix_length`: 0 for no suffix, or 4 to 8 (default 4). The suffix stays the same
  until the state is destroyed.
- `compact_names` drops the hyphens and keeps 24 characters at most, cutting the start of the
  name, never the suffix (for resources such as storage accounts).

Run the tests:

```shell
terraform -chdir=automations/naming-module test
```

## Example output

`apply` with `example.tfvars` (the suffix changes on every new state):

```text
compact_names = {
  "db" = "acmedevdbsl60"
  "logs" = "acmedevlogssl60"
  "web" = "acmedevwebsl60"
}
names = {
  "db" = "acme-dev-db-sl60"
  "logs" = "acme-dev-logs-sl60"
  "web" = "acme-dev-web-sl60"
}
suffix = "sl60"
```

## What it shows

- A module with a clear contract: validated inputs, documented outputs, no side effects.
- Validation blocks with `regex`, `contains` and `distinct` that stop bad names at plan time.
- Conditionals: `count = condition ? 1 : 0` turns a resource off, and `compact()` drops an empty part.
- `for` expressions that build one name per component.
- Tests with `plan` for known values and `apply` for the random suffix, which is only known after apply.
