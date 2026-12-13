---
name: Disk Space Report
date: 2026-12-13
language: PowerShell
summary: Lists drives whose free space is below a threshold (default 15%).
---

# Disk Space Report

PowerShell automation, 2026-12-13.

## Problem

A full disk stops services, logs and updates, and checking each drive by hand does not scale.
This script returns only the local drives that need attention.

## How to run

Windows only. It reads disk information and changes nothing.

```powershell
./automations/disk-space-report/script.ps1
./automations/disk-space-report/script.ps1 -ThresholdPercent 25
./automations/disk-space-report/script.ps1 | ConvertTo-Json
```

No output means that every drive is above the threshold.

Run the tests:

```powershell
Invoke-Pester -Path automations/disk-space-report
```

## Example output

```text
Drive SizeGB FreeGB FreePercent
----- ------ ------ -----------
C:    200.00  20.00       10.00
D:    500.00  70.00       14.00
```

## What it shows

- Parameters with defaults and validation (`ValidateRange`).
- Returning objects instead of text, so the caller chooses table, CSV or JSON.
- Filtering, sorting and shaping data in the pipeline.
- Testing system calls with Pester mocks, without depending on the real disks.
