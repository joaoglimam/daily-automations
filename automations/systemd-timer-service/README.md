---
name: Systemd Timer Service
date: 2026-12-24
language: Ansible
summary: Deploys a script as a systemd service with a timer.
---

# Systemd Timer Service

Ansible automation, 2026-12-24.

## Problem

Small recurring jobs often end up in root's crontab: no logs unless someone redirects them, no
record of the last run, and full root rights for a script that only reads. A systemd timer fixes
all three: output goes to the journal, `systemctl list-timers` shows the last and next run, and the
service can run with almost no rights. This playbook deploys a script that way.

## How to run

Ansible on Linux or WSL, with a systemd Linux target. The user needs `sudo` on the target;
add `--ask-become-pass` if `sudo` asks for a password.

```bash
ansible-playbook -i automations/systemd-timer-service/inventory.ini automations/systemd-timer-service/playbook.yml
systemctl list-timers disk-usage-log.timer
journalctl -u disk-usage-log --since today
```

- `group_vars/all.yml` sets the job: name, script, schedule (`job_schedule`, systemd calendar
  syntax, default every 15 minutes) and environment variables for the script.
- The example script logs the disk usage of `/` and warns above `DISK_WARN_PERCENT` (85).
- The service runs with `DynamicUser`, a read-only file system and `NoNewPrivileges`.
- Handlers reload systemd and restart the timer only when the script or a unit file changed.
- The units are checked with `systemd-analyze verify`, and the play fails if the timer is not active.
- To deploy another job, change the variables and point `job_script_src` to your script.

Check the syntax:

```bash
ansible-playbook -i automations/systemd-timer-service/inventory.ini automations/systemd-timer-service/playbook.yml --syntax-check
```

CI also runs `ansible-lint` and then the playbook twice. The second run must report `changed=0`.

## Example output

First run, shortened:

```text
TASK [Install the service and timer units] *************************
changed: [localhost] => (item=service)
changed: [localhost] => (item=timer)

RUNNING HANDLER [Reload systemd] ***********************************
changed: [localhost]

RUNNING HANDLER [Restart the timer] ********************************
changed: [localhost]

TASK [Check that the timer is active] ******************************
ok: [localhost] => {
    "msg": "disk-usage-log.timer is active; next run: Thu 2026-12-24 10:45:12 UTC."
}
```

```text
$ journalctl -u disk-usage-log -n 2
Dec 24 10:45:12 web01 disk-usage-log.sh[2481]: disk usage of /: 42%
Dec 24 10:45:12 web01 systemd[1]: disk-usage-log.service: Deactivated successfully.
```

## What it shows

- systemd units from templates: a `oneshot` service and a timer with `OnCalendar`, `Persistent` and a random delay.
- Service hardening with `DynamicUser`, `ProtectSystem=strict`, `PrivateTmp` and `NoNewPrivileges`.
- Handlers notified by several tasks, run in order, and `meta: flush_handlers` to apply them before enabling the timer.
- `ansible.builtin.systemd_service` to enable, start and read a unit's state, then `assert` on it.
- `systemd-analyze verify` as a check task with `changed_when: false`, so the play stays idempotent.
