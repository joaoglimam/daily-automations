---
name: Parallel Command Runner
date: 2026-12-24
language: TypeScript
summary: Runs commands in parallel with a concurrency limit and collects exit codes.
---

# Parallel Command Runner

TypeScript automation, 2026-12-24.

## Problem

Checks that do not depend on each other (lint, tests, a build, a few smoke tests) are often run
one after the other, so the slowest path is the sum of all of them. Running them with `&` in a
shell mixes their output and loses their exit codes. This runner starts them in parallel up to a
limit, keeps each command's output together, and says clearly which ones failed.

## How to run

Node.js 22.18 or later. No dependencies.

```bash
node automations/parallel-command-runner/index.ts "npm run lint" "npm run typecheck" "npm test"
node automations/parallel-command-runner/index.ts --concurrency 2 --timeout 300 "make test" "make docs" "./smoke.sh"
```

- Each command runs in the system shell (`sh` on Linux and macOS, `cmd.exe` on Windows), so quote it as one argument.
- `--concurrency` (default 4) is how many run at once. `--timeout` (seconds) stops a command
  and everything it started: the process group on Linux, `taskkill /T` on Windows.
- Each command's output is printed as one block when it finishes, then a summary in the order
  the commands were given. A timed-out command gets exit code 124, like the `timeout` command.
- Exit code: 0 when every command passed, 1 when at least one failed, 2 for wrong arguments.

Run the tests:

```bash
npx vitest run automations/parallel-command-runner
```

## Example output

```text
$ node index.ts --concurrency 2 --timeout 2 "node --version" "git --version" "./slow-check.sh" "./failing-check.sh"
--- OK in 0.0 s: node --version
v22.18.0
--- OK in 0.1 s: git --version
git version 2.47.1
--- FAILED (exit 3) in 0.1 s: ./failing-check.sh
--- TIMEOUT in 2.1 s: ./slow-check.sh

CODE  TIME     COMMAND
   0    0.0 s  node --version
   0    0.1 s  git --version
 124    2.1 s  ./slow-check.sh
   3    0.1 s  ./failing-check.sh
4 commands: 2 passed, 2 failed
```

## What it shows

- `child_process.spawn` with a shell, piped output and the `close` and `error` events wrapped in a Promise.
- A worker pool: N async workers take the next command from a shared index, with no lock needed.
- `Promise.all` over the workers, with results stored by index to keep the input order.
- Timeouts that kill a whole process tree, with the right method per operating system.
- vitest tests with a fake `run` to measure the peak concurrency, and real `node` child processes.
