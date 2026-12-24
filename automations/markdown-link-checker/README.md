---
name: Markdown Link Checker
date: 2026-12-24
language: TypeScript
summary: Finds broken relative links in Markdown files; exit code 1 on failures.
---

# Markdown Link Checker

TypeScript automation, 2026-12-24.

## Problem

Documentation rots quietly: a file is renamed or moved, and the links to it in other READMEs
still look fine until someone clicks them. This check finds every relative link that no longer
points to a file, so it can run in CI and fail the pull request that broke it.

## How to run

Node.js 22.18 or later (runs `.ts` files directly). No dependencies.

```bash
node automations/markdown-link-checker/index.ts                 # every .md under the current folder
node automations/markdown-link-checker/index.ts docs README.md  # folders and files
```

- Checks inline links and images: `[text](docs/setup.md)`, `![alt](img/flow.png)`, `[a](<my file.md>)`.
- Skips external links (`https:`, `mailto:` and other schemes), `#section` links, code fences and inline code.
- Ignores `#fragment` and `?query` when checking the file, decodes `%20`, and accepts links to folders.
- A link that starts with `/` is resolved from the folder the check runs in, like GitHub does from the repository root.
- Skips `node_modules` and `.git`.
- Exit code: 0 when every link works, 1 when at least one is broken, 2 for a wrong path or option.

Run the tests:

```bash
npx vitest run automations/markdown-link-checker
```

## Example output

```text
$ node index.ts docs-example
docs-example/README.md:2  docs/missing.md
docs-example/README.md:3  img/logo.png
docs-example/docs/guide.md:1  ../OLD.md
3 broken links in 2 files (3 relative links checked)
```

```text
$ node index.ts automations README.md
OK: 23 files, 23 relative links checked
```

## What it shows

- `async`/`await` with `node:fs/promises` (`stat`, `readdir` with `recursive`, `readFile`, `access`).
- `Promise.all` to check many links at the same time while keeping the report in a stable order.
- A regex with `matchAll`, and a small state machine to skip code fences.
- Exit codes a CI job can use: 0 OK, 1 broken links, 2 usage error.
- vitest tests that build real folders in a temporary directory and spy on `console`.
