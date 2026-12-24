---
name: Secret Scanner
date: 2026-12-24
language: PowerShell
summary: Scans files for secret-like patterns (keys, tokens, passwords) and reports findings.
---

# Secret Scanner

PowerShell automation, 2026-12-24.

## Problem

A key pasted into a config file "just to test" ends up in Git, and from there in every clone and
backup. Finding it after the push means rotating the key. This script scans a folder before the
commit or in CI, reports what looks like a secret, and fails so the change can be fixed first.

## How to run

PowerShell 7.2 or later.

```powershell
./automations/secret-scanner/script.ps1 -Path . | Format-Table
./automations/secret-scanner/script.ps1 -Path ./deploy | Export-Csv findings.csv
```

- Rules: AWS access key, GitHub token, Slack token, private key header, password in a URL, and
  a generic `password=` / `api_key:` / `token=` assignment with a literal value of 8+ characters.
- The generic rule skips variables and environment reads (`$VAR`, `${VAR}`, `$env:X`,
  `process.env.X`, `os.environ`, `%VAR%`), placeholders (`<your-token>`, `changeme`) and values marked `test-only`.
- `Match` shows only the first four characters, so the report can be shared safely.
- Skips `.git`, `node_modules`, `.terraform`, `.venv`, binary files and files over `-MaxSizeKB` (1024).
- Add `secret-scanner: ignore` on a line to accept a documented false positive.
- Exit code: 0 clean, 1 findings. It works as a pre-commit hook or a CI step.
- Patterns find likely secrets, not all of them. A finding in Git history needs rotation, not only a new commit.

Run the tests (the fake secrets are built at run time, never stored in the repository):

```powershell
Invoke-Pester -Path automations/secret-scanner
```

## Example output

```text
PS> ./script.ps1 -Path ./example-app
WARNING: 3 possible secret(s) found. Remove them, rotate them, and use a secret store.

Path            Line Rule                      Match
----            ---- ----                      -----
config\app.env     3 Password in URL           Sup3****
config\app.env     4 Generic secret assignment abcd****
scripts\sync.ps1  12 AWS access key            AKIA****
```

Run on this repository, it reports nothing and exits with 0.

## What it shows

- `Select-String` with `-AllMatches`, `-CaseSensitive` and line numbers, over many files at once.
- Regular expressions with named groups, inline `(?i)` and negative lookaheads to avoid false positives.
- Masking secrets in the output, so the report cannot leak what it found.
- Skipping folders, large files and binary files (a NUL byte in the first 8 KB).
- Pester tests with fake secrets built at run time, and an exit code a pipeline can trust.
