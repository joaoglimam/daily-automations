---
name: API Health Gate
date: 2026-12-24
language: Ansible
summary: Calls a health endpoint with the uri module and fails the play if unhealthy.
---

# API Health Gate

Ansible automation, 2026-12-24.

## Problem

A rollout that moves to the next group of servers while the API is broken turns a small problem
into an outage. Checking the health page by hand between steps is slow and easy to forget. This
playbook is a gate: it calls the health endpoint, waits a little for a fresh service, and stops
the play when the API is not healthy, saying which internal checks failed.

## How to run

Ansible on Linux or WSL.

```bash
ansible-playbook -i automations/api-health-gate/inventory.ini automations/api-health-gate/playbook.yml
ansible-playbook -i automations/api-health-gate/inventory.ini automations/api-health-gate/playbook.yml \
  -e health_gate_demo=false -e health_url=https://api.example.com/health
```

- Healthy means HTTP 200 **and** a JSON body with `"status": "ok"` (`health_expected_status`).
  A 200 with `"status": "degraded"` fails the gate.
- The endpoint gets `health_retries` tries (default 5), `health_delay` seconds apart (default 2).
- When it stays unhealthy, the play fails with the HTTP status and the names of the checks that are not `ok`.
- By default a first play starts a fake local endpoint that serves `files/health.json`, so the
  playbook runs anywhere. Set `health_gate_demo=false` for a real service.
- Import the gate play into a rollout playbook between batches (`ansible.builtin.import_playbook`).
- To see a failure, change `"cache": "ok"` to `"cache": "down"` and `"status"` to `"degraded"` in `files/health.json`.

Check the syntax:

```bash
ansible-playbook -i automations/api-health-gate/inventory.ini automations/api-health-gate/playbook.yml --syntax-check
```

CI also runs `ansible-lint` and then the playbook twice. The second run must report `changed=0`.

## Example output

A healthy API, shortened:

```text
TASK [Call the health endpoint] ************************************
ok: [localhost]

TASK [Report the healthy API] **************************************
ok: [localhost] => {
    "msg": "http://127.0.0.1:18080/health.json is healthy (HTTP 200, version 1.4.2, checks: database, cache, queue)."
}
```

A degraded API (fake answer):

```text
TASK [Call the health endpoint] ************************************
FAILED - RETRYING: [localhost]: Call the health endpoint (5 retries left).
...
TASK [Stop the play and say which checks failed] *******************
fatal: [localhost]: FAILED! => {"msg": "http://127.0.0.1:18080/health.json is not healthy after 5 tries:
  HTTP 200, status degraded, failing checks: cache."}
```

## What it shows

- The `uri` module with `return_content`, a timeout and accepted status codes, reading `json` from the answer.
- `failed_when` that defines "healthy" from both the status code and the body.
- `until`, `retries` and `delay` to give a starting service time.
- `block` and `rescue` to turn a failure into a clear message, built with `dict2items` and `rejectattr`.
- `async` with `poll: 0` to start a background process (the demo endpoint) without waiting for it.
