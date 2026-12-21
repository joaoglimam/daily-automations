---
name: JSON Config Validator
date: 2026-12-20
language: TypeScript
summary: Validates JSON config files against a schema and lists every error.
---

# JSON Config Validator

TypeScript automation, 2026-12-20.

## Problem

A broken config file is usually found when the service fails to start: a port written as a
string, a typo in a key that is then silently ignored, one replica in production. Fixing one error
and redeploying only to hit the next one wastes time. This tool checks the files before deployment
and lists every problem at once, with the exact path to each one.

## How to run

Node.js 22.18 or later. Run `npm ci` once at the repository root to install zod (pinned in
`package.json`).

```shell
node automations/json-config-validator/index.ts automations/json-config-validator/examples/*.json
```

- The schema is in `index.ts` (`ConfigSchema`): service name, environment (`dev`, `test`, `prod`),
  port, replicas (1 to 20), database (host, port, name), optional `features` and `logLevel`.
- Unknown keys are errors, because they are usually typos.
- `prod` needs at least 2 replicas.
- Every file is checked, even after one fails.
- The exit code is 0 when every file is valid, 1 when at least one is invalid or unreadable,
  and 2 for wrong usage.

Run the tests:

```shell
npx vitest run automations/json-config-validator
```

## Example output

With the two files in `examples/` (fake data):

```text
OK    automations/json-config-validator/examples/shop-api.prod.json
FAIL  automations/json-config-validator/examples/shop-api.broken.json
      service: use lowercase letters, digits and hyphens
      port: Too big: expected number to be <=65535
      replicas: Invalid input: expected number, received undefined
      database.port: Invalid input: expected number, received string
      features[1]: Invalid input: expected string, received number
      (root): Unrecognized key: "replica"
```

The exit code for this run is 1.

## What it shows

- Schema validation with zod: one schema describes the rules, `safeParse` collects every issue.
- Types from the schema (`z.infer`), so the TypeScript type and the runtime check never disagree.
- A discriminated union (`{ ok: true, config } | { ok: false, errors }`) instead of exceptions.
- A rule across two fields (`refine`): prod needs at least 2 replicas.
- Error paths turned into readable text (`database.port`, `features[1]`).
