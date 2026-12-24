---
name: Host Smoke Tests
date: 2026-12-24
language: Ansible
summary: Verifies a host's state (files, services, ports) with assert, stat and wait_for.
---

# Host Smoke Tests

Ansible automation, 2026-12-24.

## Problem

After a deployment, a patch or a reboot, someone usually checks by hand that the server "looks
right": the service is up, the port answers, a file has the right permissions. Those checks are
skipped when people are busy. This playbook writes them down once and runs them in seconds.

## How to run

Ansible on Linux or WSL, with a Linux target. No `sudo` is needed: every task only reads.

```bash
ansible-playbook -i automations/host-smoke-tests/inventory.ini automations/host-smoke-tests/playbook.yml
```

- `vars/checks.yml` is the baseline: paths (type, mode, owner), systemd services that must be
  running, ports that must answer and ports that must be closed. The example fits an Ubuntu host.
- The play fails at the first check that does not match, with a message that says what was expected.
- The `/tmp` check uses `check_mode: true`: the `file` module compares the folder with the wanted
  state and reports drift, but never changes it.
- Because nothing changes, the playbook is safe on production and also works with `--check`.
- The inventory targets the local machine. Add hosts to `[targets]` to check others.

Check the syntax:

```bash
ansible-playbook -i automations/host-smoke-tests/inventory.ini automations/host-smoke-tests/playbook.yml --syntax-check
```

CI also runs `ansible-lint` and then the playbook twice. The second run must report `changed=0`.

## Example output

A passing run, shortened:

```text
TASK [Check type, mode and owner] **********************************
ok: [localhost] => (item=/etc/passwd)
ok: [localhost] => (item=/etc/shadow)
ok: [localhost] => (item=/tmp)

TASK [Check the ports that must be closed] *************************
ok: [localhost] => (item=telnet 127.0.0.1:23)

TASK [Report the result] *******************************************
ok: [localhost] => {
    "msg": "All checks passed: 3 paths, 2 services, 1 open and 1 closed ports."
}

PLAY RECAP *********************************************************
localhost : ok=10  changed=0  unreachable=0  failed=0  skipped=0
```

A failing check names the problem:

```text
TASK [Check the services are running] ******************************
failed: [localhost] (item=nginx.service) => {"assertion": "item in ansible_facts.services",
  "msg": "nginx.service is not installed, expected running."}
```

## What it shows

- `stat` with `register` and a loop, then `assert` over `results` with `item.item` for the input.
- `service_facts` to read systemd state, and `assert` with clear `fail_msg` texts.
- `wait_for` with `state: started` and `state: stopped` to test ports both ways.
- `check_mode: true` on one task to detect drift without fixing it.
- A read-only playbook: idempotent by design, safe to run anywhere and in `--check` mode.
