---
name: Module With Tests
date: 2026-12-24
language: Terraform
summary: Small subnet-planning module covered by native terraform test files that assert its outputs.
---

# Module With Tests

Terraform automation, 2026-12-24.

## Problem

Subnet ranges are usually worked out by hand in a spreadsheet and then typed into Terraform.
A typo gives two subnets that overlap, and nobody notices until a deployment fails. This module
computes the ranges from one VPC CIDR, and its tests prove the result before any cloud is involved.

## How to run

Terraform 1.9 or later. The module has no provider and no resources: it only computes outputs.

```hcl
module "network" {
  source = "./automations/module-with-tests"

  vpc_cidr = "10.0.0.0/16"
  zones    = ["us-east-1a", "us-east-1b", "us-east-1c"]
  # tiers   = ["public", "private"]   (default)
  # newbits = 4                       (default: a /16 becomes /20 subnets)
}
```

- Subnets are numbered tier by tier, then zone by zone. Adding a tier at the end keeps every
  existing CIDR; adding a zone renumbers the later tiers, so plan zones up front.
- The variables reject a bad CIDR, a CIDR with host bits set, duplicate zones or tiers, more subnets
  than fit, and subnets smaller than `/28`.
- `examples/basic` shows a full call of the module.

Run the tests:

```shell
terraform -chdir=automations/module-with-tests init
terraform -chdir=automations/module-with-tests test
```

## Example output

`terraform test`:

```text
tests/example.tftest.hcl... pass
  run "basic_example_plans"... pass
tests/outputs.tftest.hcl... pass
  run "splits_the_vpc_by_tier_then_zone"... pass
  run "keeps_existing_cidrs_when_a_tier_is_added_at_the_end"... pass
  run "uses_smaller_subnets_with_more_newbits"... pass
tests/validation.tftest.hcl... pass
  run "rejects_an_invalid_cidr"... pass
  ...
Success! 10 passed, 0 failed.
```

Outputs of `examples/basic` (fake values):

```text
private_subnets = ["10.0.48.0/20", "10.0.64.0/20", "10.0.80.0/20"]
public_subnets  = ["10.0.0.0/20", "10.0.16.0/20", "10.0.32.0/20"]
```

## What it shows

- `terraform test` with several files: outputs, input validation, and an example run through a `module` block.
- `assert` on whole outputs, `expect_failures` for each validation rule, and per-run `variables`.
- `cidrsubnet`, `flatten` and nested `for` expressions to build a map keyed by tier and zone.
- Validation that reads another variable (Terraform 1.9+), with `try()` for safe checks.
- A module with no resources, so every test runs at plan time in a second.
