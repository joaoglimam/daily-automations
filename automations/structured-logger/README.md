---
name: Structured Logger
date: 2026-12-24
language: PowerShell
summary: PowerShell module with Write-StructuredLog, levels, JSON lines and size-based rotation.
---

# Structured Logger

PowerShell automation, 2026-12-24.

## Problem

Scripts that log with `Write-Host` or free text leave files nobody can search: no level,
no consistent timestamp, and a log that grows until the disk is full. This module gives every
script one command that writes one JSON object per line, filters by level and rotates the file.

## How to run

PowerShell 7.2 or later.

```powershell
Import-Module ./automations/structured-logger/StructuredLogger.psd1
$PSDefaultParameterValues['Write-StructuredLog:Path'] = './logs/deploy.log'

Write-StructuredLog 'Deploy started' -Data @{ version = '1.4.2' }
Write-StructuredLog 'Health check failed' -Level Warning -Data ([ordered]@{ host = 'web01.example.com'; attempt = 2 })
Write-StructuredLog 'Details for debugging' -Level Debug   # skipped: the default -MinimumLevel is Info
```

- Levels: `Debug`, `Info` (default), `Warning`, `Error`. `-MinimumLevel` skips anything below it.
- `-Data` adds extra fields after `timestamp`, `level` and `message`. Those three names are reserved.
- Rotation: when the next line would pass `-MaxSizeKB` (default 1024), `deploy.log` becomes
  `deploy.log.1`, older files move up one number, and only `-MaxFiles` (default 5) are kept.
- The folder is created when missing. Entries are written even when the caller uses `-WhatIf`.
- `-PassThru` returns the entry as an object.
- The command is not called `Write-Log`: PowerShell 6.1+ on Windows already has a command with that name.

Run the tests:

```powershell
Invoke-Pester -Path automations/structured-logger
```

## Example output

`logs/deploy.log` after the commands above:

```text
{"timestamp":"2026-12-24T19:40:02.1186644Z","level":"INFO","message":"Deploy started","version":"1.4.2"}
{"timestamp":"2026-12-24T19:40:02.1746627Z","level":"WARNING","message":"Health check failed","host":"web01.example.com","attempt":2}
```

Each line is valid JSON, so it can be filtered without a custom parser:

```powershell
Get-Content ./logs/deploy.log | ConvertFrom-Json | Where-Object level -eq 'WARNING'
```

## What it shows

- A script module (`.psm1`) with a manifest (`.psd1`) that exports only the public function.
- An advanced function with validated parameters, `[OutputType]` and comment-based help.
- `$PSDefaultParameterValues` to set the path once, instead of a global variable.
- Size-based rotation with `Move-Item`, and `-WhatIf:$false` so logging still works in a dry run.
- Pester tests with `TestDrive`, and `Mock -ModuleName` to freeze `Get-Date` inside the module.
