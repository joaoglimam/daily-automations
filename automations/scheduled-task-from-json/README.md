---
name: Scheduled Task From JSON
date: 2026-12-24
language: PowerShell
summary: Registers or updates a Windows scheduled task from a JSON definition (idempotent).
---

# Scheduled Task From JSON

PowerShell automation, 2026-12-24.

## Problem

Scheduled tasks created by clicking through Task Scheduler differ from server to server, and
nobody can review what changed. This script keeps the tasks in a JSON file that can live in Git,
and makes each machine match it. Running it again changes nothing unless the file or the task changed.

## How to run

Windows with PowerShell 7.2 or later (the ScheduledTasks module ships with Windows).

```powershell
./automations/scheduled-task-from-json/script.ps1 -Path ./automations/scheduled-task-from-json/tasks.json -WhatIf
./automations/scheduled-task-from-json/script.ps1 -Path ./tasks.json | Format-Table
```

- `tasks.json` holds one task or a list. Each task has `name`, optional `path` (default `\`),
  `description`, `action` (`execute`, optional `arguments` and `workingDirectory`),
  `trigger` (`Daily` or `Weekly` with `at` as `HH:mm`, `Weekly` also with `daysOfWeek`, or `AtStartup`)
  and `enabled` (default `true`).
- Each task is compared field by field with the existing one: Created, Updated (with the fields
  that changed), Unchanged, Skipped (`-WhatIf`) or Failed. One failure does not stop the others.
- The file is checked first, with a clear message for a missing field, a bad time or an unknown trigger.
- Tasks run as the user who registers them. A custom `path` or tasks for other users may need an elevated session.
- The exit code is 1 when at least one task failed.

Run the tests (Task Scheduler is mocked, nothing is registered):

```powershell
Invoke-Pester -Path automations/scheduled-task-from-json
```

## Example output

First run:

```text
Name                               Result  Changes
----                               ------  -------
\DailyAutomations\DailyDiskReport  Created
\DailyAutomations\WeeklyLogCleanup Created
```

Second run, after `"at": "06:30"` became `"07:00"` in the file:

```text
Name                               Result    Changes
----                               ------    -------
\DailyAutomations\DailyDiskReport  Updated   trigger
\DailyAutomations\WeeklyLogCleanup Unchanged
```

## What it shows

- The ScheduledTasks module: `New-ScheduledTaskAction`, `New-ScheduledTaskTrigger`,
  `New-ScheduledTaskSettingsSet`, `Get-ScheduledTask`, `Register-ScheduledTask -Force`.
- Idempotency: read the current state, compare it with the wanted state, change only the difference.
- Validating JSON input before any change, with defaults filled in once.
- Weekdays stored as bit flags (Sunday = 1 ... Saturday = 64).
- `SupportsShouldProcess`, per-item `try`/`catch`, and Pester tests that mock Task Scheduler.
