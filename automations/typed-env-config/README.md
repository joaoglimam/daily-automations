---
name: Typed Env Config
date: 2026-12-24
language: TypeScript
summary: Loads config from environment variables with typed validation and redacted logging.
---

# Typed Env Config

TypeScript automation, 2026-12-24.

## Problem

Apps read `process.env.PORT` in many places, as text, with a different default in each. A typo in
a variable shows up hours later as a strange bug, and the usual "print the config at startup"
puts the database password in the logs. This module reads every variable once, checks and converts
it, stops at startup with a list of all problems, and logs the config with the secrets hidden.

## How to run

Node.js 22.18 or later. Uses `zod` from the repository's `package.json`.

```bash
npm ci
DATABASE_URL=postgres://app:secret@db.example.com/inventory API_TOKEN=... node automations/typed-env-config/index.ts
node automations/typed-env-config/index.ts --env-file .env
```

- Variables: `APP_NAME`, `PORT` (1–65535, default 8080), `LOG_LEVEL` (`debug`/`info`/`warn`/`error`),
  `DATABASE_URL` (required, `postgres://`), `API_TOKEN` (required, 20+ characters),
  `ALLOWED_ORIGINS` (comma-separated URLs), `ENABLE_METRICS` (`true`/`false`, `1`/`0`, `yes`/`no`).
- An empty variable (`PORT=`) counts as not set, so the default applies.
- All problems are listed at once. The messages name the variable and the rule, never the value.
- The printed config shows `API_TOKEN` as `****` and hides the password inside `DATABASE_URL`.
- `--env-file` reads a `.env` file; real environment variables win over it.
- Exit code: 0 valid, 1 invalid configuration, 2 wrong arguments or unreadable file.
- In an app, call `loadConfig(process.env)` once at startup and pass the typed `AppConfig` around.

Run the tests:

```bash
npx vitest run automations/typed-env-config
```

## Example output

```text
$ node index.ts --env-file .env
APP_NAME        = inventory-api
PORT            = 9090
LOG_LEVEL       = info
DATABASE_URL    = postgres://app:****@db.example.com:5432/inventory
API_TOKEN       = ****
ALLOWED_ORIGINS = https://app.example.com
ENABLE_METRICS  = false

$ PORT=abc LOG_LEVEL=loud API_TOKEN=short node index.ts
Invalid configuration:
  PORT: Invalid input: expected number, received NaN
  LOG_LEVEL: Invalid option: expected one of "debug"|"info"|"warn"|"error"
  DATABASE_URL: is required
  API_TOKEN: must have at least 20 characters
```

## What it shows

- A `zod` schema as the single source of truth, with `z.infer` for the `AppConfig` type.
- Converting text from `process.env`: `z.coerce.number()`, a flag `transform`, and a list `transform` + `pipe`.
- Fail-fast validation that collects every issue with `safeParse`.
- Redaction for logs: secret keys masked, and passwords removed from URLs with a regex.
- `node:util` `parseArgs` and `parseEnv` for the CLI and the `.env` file, with no extra dependency.
