---
name: Local File Inventory
date: 2026-12-15
language: Terraform
summary: Generates an Ansible inventory file from input variables using the local provider.
---

# Local File Inventory

Terraform automation, 2026-12-15.

## Problem

An inventory file edited by hand collects mistakes: a wrong IP address, the same address twice,
a host in the wrong group. This configuration checks the host list first and then writes the file.

## How to run

Terraform 1.7 or later. No cloud account is needed.

```shell
terraform -chdir=automations/local-file-inventory init
terraform -chdir=automations/local-file-inventory apply -var-file=example.tfvars
```

- `hosts` is required. `example.tfvars` shows the format with fake hosts.
- `output_path` defaults to `inventory.ini` in this folder. Git ignores that file.
- `terraform destroy -var-file=example.tfvars` deletes the generated file.

Run the tests:

```shell
terraform -chdir=automations/local-file-inventory test
```

## Example output

The `inventory.ini` generated from `example.tfvars`:

```ini
# Managed by Terraform. Manual changes will be overwritten.

[db]
db-01 ansible_host=192.0.2.21

[web]
web-01 ansible_host=192.0.2.11
web-02 ansible_host=192.0.2.12
```

## What it shows

- Typed input variables, with validation that stops a bad value before anything is written.
- A `for` expression that groups the hosts, and a template that renders them.
- Outputs that other tools can read, such as `terraform output -json`.
- A pinned provider with a committed lock file, and tests for valid and invalid input.
