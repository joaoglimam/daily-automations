---
name: CSV to JSON
date: 2026-12-20
language: PowerShell
summary: Converts a CSV file to JSON, with optional column filtering.
---

# CSV to JSON

PowerShell automation, 2026-12-20.

## Problem

Exports from inventory tools, spreadsheets and admin consoles usually come as CSV, but APIs,
pipelines and config tools want JSON. Converting by hand loses columns, keeps stray spaces and
turns a one-row file into an object instead of a list. This script does the conversion the same
way every time and keeps only the columns you ask for.

## How to run

PowerShell 7 or later.

```powershell
./automations/csv-to-json/script.ps1 -Path servers.csv
./automations/csv-to-json/script.ps1 -Path servers.csv -Column Name, Address -OutFile servers.json
./automations/csv-to-json/script.ps1 -Path export.csv -Delimiter ';' -Compress
```

- `-Column` keeps only those columns, in that order. Names are matched without case;
  an unknown name stops the script and lists the real columns.
- Values are trimmed, and empty cells become `null`.
- The result is always a JSON array, also for one row (`[{...}]`) or none (`[]`).
- `-OutFile` writes UTF-8 instead of printing. It supports `-WhatIf` and `-Confirm`.

Run the tests:

```powershell
Invoke-Pester -Path automations/csv-to-json
```

## Example output

`servers.csv` (fake data):

```text
Name,Address,Role,Owner
web01,192.0.2.11,web,team-a
db01, 192.0.2.21 ,database,
```

`./script.ps1 -Path servers.csv -Column name, Address, Owner`:

```json
[
  {
    "Name": "web01",
    "Address": "192.0.2.11",
    "Owner": "team-a"
  },
  {
    "Name": "db01",
    "Address": "192.0.2.21",
    "Owner": null
  }
]
```

## What it shows

- `Import-Csv` and `ConvertTo-Json`, with `-InputObject @(...)` so one row still gives an array.
- Calculated properties (`@{ Name = ...; Expression = { ... } }`) built in a loop, one per column,
  with `GetNewClosure()` so each one keeps its own column name.
- Input checks with clear errors: missing file, unknown column.
- `SupportsShouldProcess`, so writing the file honours `-WhatIf`.
- Pester tests on temporary files in `$TestDrive`.
