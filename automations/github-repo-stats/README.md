---
name: GitHub Repo Stats
date: 2026-12-24
language: TypeScript
summary: Prints stars, forks and open issues for a list of public repos.
---

# GitHub Repo Stats

TypeScript automation, 2026-12-24.

## Problem

Choosing between open-source tools, or keeping an eye on the ones a team depends on, starts with
the same numbers: stars, forks, open issues, and whether the project is still pushed to or archived.
Opening each page by hand does not scale past a few repositories. This CLI prints them in one table.

## How to run

Node.js 22.18 or later. Uses `zod` from the repository's `package.json`.

```bash
npm ci
node automations/github-repo-stats/index.ts example-org/tools example-org/docs
node automations/github-repo-stats/index.ts --json example-org/tools > stats.json
```

- Every repository is requested at the same time, with a 10-second timeout each.
- Without a token GitHub allows 60 requests per hour. Set `GITHUB_TOKEN` for 5,000; it is only
  sent as a header.
- A missing or private repository, a rate limit or a network error is reported on standard error
  for that repository; the others are still printed.
- Exit code: 0 when every repository was read, 1 when at least one failed, 2 for wrong arguments.

Run the tests (no network: `fetch` is a fake):

```bash
npx vitest run automations/github-repo-stats
```

## Example output

```text
$ node index.ts example-org/tools example-org/old example-org/gone
example-org/gone: not found (or private)
REPO               STARS  FORKS  OPEN ISSUES  LAST PUSH
example-org/tools   1520     87           14  2026-12-20
example-org/old        3      0            0  2021-05-01 (archived)
$ echo $?
1
```

## What it shows

- Node's built-in `fetch` with headers and `AbortSignal.timeout`.
- Typed API responses: a `zod` schema checks the JSON at runtime and gives the TypeScript type.
- `Promise.allSettled`, so one failing request does not hide the other results.
- Dependency injection: `main()` takes the `fetch` function and the token, so tests need no network.
- vitest tests with real `Response` objects for success, 404, rate limit, bad JSON and network errors.
