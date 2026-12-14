---
name: Env File Validator
date: 2026-12-13
language: TypeScript
summary: Checks a .env file against a list of required keys and reports missing or empty ones.
---

# Env File Validator

TypeScript automation, 2026-12-13.

## Problem

A deployment often fails because one variable is missing from the `.env` file, and the error
only appears when the application starts. This script finds the gap before the deployment.

## How to run

Node.js 22.18 or later, no runtime dependencies.

```shell
node automations/env-file-validator/index.ts --env .env --required DB_HOST,DB_USER,API_KEY
node automations/env-file-validator/index.ts --env .env --example .env.example
```

- `--example` takes the required keys from another file and ignores its values.
- `--env` defaults to `.env` in the current folder.
- Only key names are printed, never values, so the output is safe for CI logs.
- The exit code is 0 when all keys are set, 1 when a key is missing or empty, and 2 for wrong
  options or a file that cannot be read.

Run the tests:

```shell
npx vitest run automations/env-file-validator
```

## Example output

For this `.env`, with `--required DB_HOST,DB_USER,API_KEY`:

```text
DB_HOST=db.example.com
API_KEY=
```

```text
MISSING  DB_USER
EMPTY    API_KEY
```

## What it shows

- Types that describe the result and the two valid option combinations.
- Reading files with `node:fs` and handling a file that does not exist.
- Command-line arguments and `.env` parsing with `node:util`, without extra packages.
- Exit codes that let a CI pipeline stop before a bad deployment.
