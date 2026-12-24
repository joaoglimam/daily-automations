---
name: REST API Paginator
date: 2026-12-24
language: PowerShell
summary: Fetches all pages of a public REST API (GitHub public repos) and exports to CSV.
---

# REST API Paginator

PowerShell automation, 2026-12-24.

## Problem

Most REST APIs return results one page at a time. A script that reads only the first response
quietly misses everything after it: an inventory of 250 repositories shows 100. This script
follows the API's own "next page" links until the end and exports the complete list to CSV.

## How to run

PowerShell 7.2 or later. No module to install.

```powershell
./automations/rest-api-paginator/script.ps1 -Owner example-org -OwnerType orgs -OutputPath ./repos.csv
./automations/rest-api-paginator/script.ps1 -Owner example-user -Verbose   # shows each page
./automations/rest-api-paginator/script.ps1 -Owner example-user -WhatIf    # fetches, writes nothing
```

- `-OwnerType` is `users` (default) or `orgs`. `-MaxPages` (default 20, so 2,000 repositories)
  stops a runaway loop and warns when more pages exist.
- Without a token GitHub allows 60 requests per hour. Set `$env:GITHUB_TOKEN` for 5,000; it is
  sent only as a header and never printed. A rate-limit error says so clearly.
- The CSV has one row per repository, most stars first: Name, Stars, Forks, OpenIssues,
  Language, Archived, UpdatedAt (UTC date), Url.

Run the tests (no network: the API is mocked):

```powershell
Invoke-Pester -Path automations/rest-api-paginator
```

## Example output

```text
PS> ./script.ps1 -Owner example-org -OwnerType orgs -Verbose
VERBOSE: Page 1: https://api.github.com/orgs/example-org/repos?per_page=100&page=1
VERBOSE: Page 2: https://api.github.com/organizations/1000001/repos?per_page=100&page=2

Owner       Repositories Path
-----       ------------ ----
example-org          142 ./repos.csv
```

`repos.csv` (fake data):

```text
"Name","Stars","Forks","OpenIssues","Language","Archived","UpdatedAt","Url"
"deploy-tools","412","37","5","PowerShell","False","2026-12-20","https://github.com/example-org/deploy-tools"
"infra-docs","96","12","0","","False","2026-11-02","https://github.com/example-org/infra-docs"
```

## What it shows

- Pagination by the `Link` header (`rel="next"`), with a page limit as a safety net.
- `Invoke-WebRequest` with headers, JSON with `ConvertFrom-Json`, and `Export-Csv`.
- Error handling for `HttpResponseException`, with a clear message for rate limits.
- A secret read from the environment, sent only in a header.
- `SupportsShouldProcess` so `-WhatIf` fetches but does not write the file.
- Pester tests that mock `Invoke-WebRequest` with fake pages, headers and errors.
