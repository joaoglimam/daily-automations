---
name: Base Packages
date: 2026-12-15
language: Ansible
summary: Installs a list of base packages on the target host from a vars file.
---

# Base Packages

Ansible automation, 2026-12-15.

## Problem

Every new server needs the same basic tools, and installing them by hand leaves small differences
between hosts. This playbook installs one list everywhere and can run again at any time.

## How to run

Ansible on Linux or WSL, with a Debian or Ubuntu target. The user needs `sudo` on the target;
add `--ask-become-pass` if `sudo` asks for a password.

```bash
ansible-playbook -i automations/base-packages/inventory.ini automations/base-packages/playbook.yml
```

- Edit `vars/packages.yml` to change the list.
- The inventory targets the local machine. Add hosts to the `[base]` group to reach others.
- Add `--check` to see what would change without installing anything.
- Removing a package from the list does not uninstall it.

Check the syntax:

```bash
ansible-playbook -i automations/base-packages/inventory.ini automations/base-packages/playbook.yml --syntax-check
```

CI also runs `ansible-lint` and then the playbook twice. The second run must report `changed=0`.

## Example output

First run, shortened:

```text
TASK [Install the packages] ****************************************
changed: [localhost]

TASK [Verify that every package is installed] **********************
ok: [localhost] => {
    "changed": false,
    "msg": "Installed: curl, git, htop, jq, ncdu, tree, unzip"
}

PLAY RECAP *********************************************************
localhost : ok=5  changed=1  unreachable=0  failed=0  skipped=0
```

## What it shows

- An inventory group, ordered tasks, and variables kept in their own file.
- Idempotency: the playbook describes the final state, so a second run changes nothing.
- Root access (`become`) only for the task that needs it.
- Checks before the change (system and list) and after it (packages really installed).
