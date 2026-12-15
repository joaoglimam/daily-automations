---
name: Service Watchdog
date: 2026-12-15
language: PowerShell
summary: Checks a list of Windows services and starts the stopped ones (supports -WhatIf).
---

# Service Watchdog

PowerShell automation, 2026-12-15.

## Problem

A service that stops during the night is often noticed only when a user complains.
This script checks a list of services, starts the stopped ones and reports the result for each one.

## How to run

Windows only. Starting a service usually needs an elevated session (Run as administrator);
`-WhatIf` does not.

```powershell
./automations/service-watchdog/script.ps1 -Name Spooler, W32Time -WhatIf
./automations/service-watchdog/script.ps1 -Name Spooler, W32Time
```

- `-WhatIf` shows what would start and changes nothing. `-Confirm` asks before each start.
- Names must be exact. Wildcards are rejected, so nothing outside the list is started.
- Disabled and paused services are reported, not changed.
- The exit code is 0 when every service is running at the end, and 1 when at least one is not.
- It checks once and ends. Use Task Scheduler to run it at an interval.

Run the tests:

```powershell
Invoke-Pester -Path automations/service-watchdog
```

## Example output

```text
Name            Result  Detail
----            ------  ------
ExampleWeb      Running
ExampleQueue    Started
ExampleReports  Skipped Startup type is Disabled
ExampleBilling  Failed  Cannot find any service with service name 'ExampleBilling'.
```

## What it shows

- An advanced function with validation and pipeline input.
- `SupportsShouldProcess`, so `-WhatIf` and `-Confirm` work as in the built-in cmdlets.
- `try`/`catch` inside the loop, so one broken service does not stop the others.
- Checking the status again after the start, instead of trusting that the command worked.
- Pester mocks with fake services, so the tests never touch a real one.
