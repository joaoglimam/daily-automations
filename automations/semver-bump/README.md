---
name: Semver Bump
date: 2026-12-16
language: TypeScript
summary: Bumps major/minor/patch in a version string or package.json.
---

# Semver Bump

TypeScript automation, 2026-12-16.

## Problem

Editing a version by hand before a release is easy to get wrong, such as `1.4.2` to `1.5.2`
instead of `1.5.0`. This script applies the Semantic Versioning rules the same way every time.

## How to run

Node.js 22.18 or later, no runtime dependencies.

```shell
node automations/semver-bump/index.ts minor 1.4.2
node automations/semver-bump/index.ts patch --file package.json --dry-run
node automations/semver-bump/index.ts patch --file package.json
```

- `major` resets minor and patch to 0; `minor` resets patch to 0.
- Only the version changes in the file; indentation and line endings stay the same.
- `--dry-run` prints the new version without writing the file.
- `package-lock.json` is not updated; run `npm install --package-lock-only` after it.
- Pre-release versions such as `1.0.0-beta.1` and a `v` prefix are rejected.
- The exit code is 0 on success and 2 for wrong options, an invalid version or an unreadable file.

Run the tests:

```shell
npx vitest run automations/semver-bump
```

## Example output

For `minor 1.4.2`:

```text
1.5.0
```

For `minor 1.4`, on standard error:

```text
Invalid version "1.4": expected MAJOR.MINOR.PATCH.
Usage: index.ts <major|minor|patch> (<version> | --file <package.json> [--dry-run])
```

## What it shows

- A union type for the bump, with a type guard that checks the command-line text.
- A `switch` that the compiler verifies: a missing case is a type error.
- Functions without side effects for the rules, and file access only in `main`.
- Errors that become a clear message and an exit code, before the file is touched.
