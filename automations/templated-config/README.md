---
name: Templated Config
date: 2026-12-24
language: Ansible
summary: Renders an app config from a Jinja2 template with per-environment variables.
---

# Templated Config

Ansible automation, 2026-12-24.

## Problem

The same application runs in several environments with small differences: log level, number of
workers, database host. Keeping one hand-edited config per environment means the files drift apart.
This playbook keeps one template, defaults for everyone, and only the differences per environment.

## How to run

Ansible on Linux or WSL. Nothing outside this folder is changed.

```bash
ansible-playbook -i automations/templated-config/inventory.ini automations/templated-config/playbook.yml
```

- `group_vars/all.yml` has the defaults. `group_vars/dev.yml` and `group_vars/prod.yml` override
  only what is different. Ansible picks the files by the host's group in `inventory.ini`.
- The result is `rendered/<env>/app.ini`. Git ignores the `rendered` folder.
- The variables are checked first. The rendered file is parsed before it replaces the old one,
  so a broken template never reaches the real file.
- Add `--check --diff` to see what would change without writing anything.
- Add `--limit dev` to render only one environment.

Check the syntax:

```bash
ansible-playbook -i automations/templated-config/inventory.ini automations/templated-config/playbook.yml --syntax-check
```

CI also runs `ansible-lint` and then the playbook twice. The second run must report `changed=0`.

## Example output

`rendered/prod/app.ini` (fake values):

```ini
#
# Ansible managed
#
[app]
name = inventory-api
environment = prod
port = 8080
log_level = info
workers = 8

[database]
host = db.prod.example.com
port = 5432
pool_size = 20

[features]
audit_log = true
new_dashboard = false
```

First run, shortened:

```text
TASK [Render app.ini from the template] ****************************
changed: [app-dev]
changed: [app-prod]

RUNNING HANDLER [Show the new config] ******************************
ok: [app-dev] => {"msg": "dev: .../rendered/dev/app.ini was updated (log_level=debug, workers=2)."}
ok: [app-prod] => {"msg": "prod: .../rendered/prod/app.ini was updated (log_level=info, workers=8)."}
```

A second run reports `changed=0`, and the handler does not run.

## What it shows

- A Jinja2 template with variables, a `for` loop over a dictionary and filters (`dictsort`, `bool`, `lower`, `comment`).
- `group_vars`: defaults in `all.yml`, overridden per environment group.
- `assert` to check the variables before anything is written.
- `validate` on the template task, so only a file that parses replaces the old one.
- A handler that runs only for the environments whose file really changed.
