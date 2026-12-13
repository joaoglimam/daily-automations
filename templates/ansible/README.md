---
name: __NAME__
language: __LANGUAGE__
summary: TODO
---

# __NAME__

__LANGUAGE__ automation, __DATE__.

## Problem

TODO: the manual task this replaces, in one or two sentences.

## How to run

```bash
ansible-playbook -i automations/__DATE__-__SLUG__/inventory.ini automations/__DATE__-__SLUG__/playbook.yml
```

Run the tests:

```bash
ansible-playbook -i automations/__DATE__-__SLUG__/inventory.ini automations/__DATE__-__SLUG__/playbook.yml --syntax-check
```

## Example output

```text
Hello from __SLUG__
```

## What it shows

- TODO: the fundamentals this automation practises.
