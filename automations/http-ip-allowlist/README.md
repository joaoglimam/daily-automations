---
name: HTTP IP Allowlist
date: 2026-12-24
language: Terraform
summary: Pulls GitHub's published IP ranges with the http data source and writes an allowlist file.
---

# HTTP IP Allowlist

Terraform automation, 2026-12-24.

## Problem

A server that accepts GitHub webhooks should only accept them from GitHub. GitHub publishes its
address ranges, but they change, and a list copied once into a firewall goes stale. This
configuration reads the published list on every plan and writes the allowlist file from it.

## How to run

Terraform 1.7 or later. Network access to `api.github.com`; no account or token needed.

```shell
terraform -chdir=automations/http-ip-allowlist init
terraform -chdir=automations/http-ip-allowlist apply
terraform -chdir=automations/http-ip-allowlist apply -var 'services=["hooks","actions"]' -var ip_version=both
terraform -chdir=automations/http-ip-allowlist apply -var format=nginx -var output_path=/etc/nginx/github-hooks.conf
```

- `services` are keys of `https://api.github.com/meta` (default `["hooks"]`, the webhook senders).
- `ip_version` is `ipv4` (default), `ipv6` or `both`. Ranges are merged, de-duplicated and sorted as text.
- `format` is `plain` (one CIDR per line) or `nginx` (`allow` lines followed by `deny all;`).
- The plan stops if the API does not answer 200, and refuses to write an empty list, because an
  nginx file with only `deny all;` would block everyone.
- Running `apply` again rewrites the file only when GitHub changed its ranges.

Run the tests (no network: the http data source is overridden with fake ranges):

```shell
terraform -chdir=automations/http-ip-allowlist test
```

## Example output

`allowlist.txt` with `format=nginx` (documentation ranges, not GitHub's real ones):

```text
# GitHub hooks IPv4 ranges from https://api.github.com/meta. Managed by Terraform.
allow 192.0.2.0/28;
allow 198.51.100.0/24;
deny all;
```

```text
Apply complete! Resources: 1 added, 0 changed, 0 destroyed.

Outputs:

allowlist_path = "allowlist.txt"
range_count = 2
ranges = ["192.0.2.0/28", "198.51.100.0/24"]
```

## What it shows

- The `http` data source with request headers, and `jsondecode` of its body.
- A `postcondition` on the data source (status 200) and a `precondition` on the resource (no empty list).
- `flatten`, `distinct`, `sort` and a filtering `for` expression to build the list.
- Validated variables that pick services, IP version and output format.
- `override_data` in `terraform test`, so the tests never call the real API.
