---
name: User Management
date: 2026-12-20
language: Ansible
summary: Creates or removes users from a vars list, with a handler on change.
---

# User Management

Ansible automation, 2026-12-20.

## Problem

Creating and removing accounts by hand on each server leaves traces: a former colleague's account
that was never removed, a user missing a group on one host. This playbook keeps the accounts in one
reviewed list and makes every host match it. Only a real change is written to an audit log.

## How to run

Ansible on Linux or WSL, with a Linux target. The user needs `sudo` on the target;
add `--ask-become-pass` if `sudo` asks for a password.

```bash
ansible-playbook -i automations/user-management/inventory.ini automations/user-management/playbook.yml
```

- Edit `vars/users.yml`. Each user has a `name` and a `state` (`present` or `absent`), and can
  have a `comment`, a `shell` (default `/bin/bash`) and `groups`.
- `groups` is the complete list: a group missing from it is taken away from the user.
  Every group must also be in `managed_groups`.
- `absent` removes the account and its home folder. The playbook refuses to remove `root` or
  the account it connects with.
- No passwords are set: new accounts are locked until a password or an SSH key is added.
- The inventory targets the local machine. Add hosts to the `[servers]` group to reach others.
- Add `--check --diff` to see what would change without changing anything.

Check the syntax:

```bash
ansible-playbook -i automations/user-management/inventory.ini automations/user-management/playbook.yml --syntax-check
```

CI also runs `ansible-lint` and then the playbook twice. The second run must report `changed=0`.

## Example output

First run, shortened:

```text
TASK [Create or update the present users] **************************
changed: [localhost] => (item=deploy)
changed: [localhost] => (item=alice)
changed: [localhost] => (item=backupsvc)
skipping: [localhost] => (item=olduser)

RUNNING HANDLER [Write the audit log] *******************************
changed: [localhost]

PLAY RECAP **********************************************************
localhost : ok=8  changed=3  unreachable=0  failed=0  skipped=0
```

The line added to `/var/log/user-management.log`:

```text
2026-12-20T18:42:07Z changed: deploy, alice, backupsvc
```

A second run reports `changed=0`, and the handler does not run.

## What it shows

- Loops over a list of dictionaries, with `loop_control.label` to keep the output short.
- `when` conditions that send each user to the create task or the remove task.
- A handler: notified by both tasks, it runs once at the end, and only if something changed.
- `register` to tell the handler which users changed.
- Checks before the change (valid names, known groups, protected accounts) and after it (`getent`).
