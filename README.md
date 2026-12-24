# Daily Automations

[![CI](https://github.com/joaoglimam/daily-automations/actions/workflows/ci.yml/badge.svg)](https://github.com/joaoglimam/daily-automations/actions/workflows/ci.yml)

Small, tested DevOps automations, two a day when possible, in six languages: PowerShell, Python,
TypeScript, Bash, Terraform and Ansible. Each one lives in its own folder with a short README and tests,
and is merged through a pull request once CI is green. See the [roadmap](ROADMAP.md) for what comes next.

## Index

<!-- INDEX:START -->
| Date | Automation | Language | What it does |
|---|---|---|---|
| 2026-12-24 | [API Health Gate](automations/api-health-gate/) | Ansible | Calls a health endpoint with the uri module and fails the play if unhealthy. |
| 2026-12-24 | [Bash Script Template](automations/bash-script-template/) | Bash | Production-ready script template with usage, getopts, logging, trap and cleanup. |
| 2026-12-24 | [Cert Expiry Checker](automations/cert-expiry-checker/) | Python | Checks TLS certificate expiry for a list of hosts and warns under N days. |
| 2026-12-24 | [Cron Installer](automations/cron-installer/) | Bash | Adds or updates a cron entry without creating duplicates. |
| 2026-12-24 | [Docker Nginx](automations/docker-nginx/) | Terraform | Runs an nginx container with a port mapping using the docker provider. |
| 2026-12-24 | [Endpoint Latency Table](automations/endpoint-latency-table/) | Bash | Hits a list of endpoints with curl and prints status code and latency. |
| 2026-12-24 | [GitHub Repo Stats](automations/github-repo-stats/) | TypeScript | Prints stars, forks and open issues for a list of public repos. |
| 2026-12-24 | [Holiday Deploy Guard](automations/holiday-deploy-guard/) | Python | Checks a public holidays API and blocks a deploy (exit 1) on holidays. |
| 2026-12-24 | [Host Smoke Tests](automations/host-smoke-tests/) | Ansible | Verifies a host's state (files, services, ports) with assert, stat and wait_for. |
| 2026-12-24 | [HTTP IP Allowlist](automations/http-ip-allowlist/) | Terraform | Pulls GitHub's published IP ranges with the http data source and writes an allowlist file. |
| 2026-12-24 | [Log Analyzer CLI](automations/log-analyzer-cli/) | Python | CLI with subcommands that shows top errors and an error-rate timeline from logs. |
| 2026-12-24 | [Markdown Link Checker](automations/markdown-link-checker/) | TypeScript | Finds broken relative links in Markdown files; exit code 1 on failures. |
| 2026-12-24 | [Module With Tests](automations/module-with-tests/) | Terraform | Small subnet-planning module covered by native terraform test files that assert its outputs. |
| 2026-12-24 | [Parallel Command Runner](automations/parallel-command-runner/) | TypeScript | Runs commands in parallel with a concurrency limit and collects exit codes. |
| 2026-12-24 | [REST API Paginator](automations/rest-api-paginator/) | PowerShell | Fetches all pages of a public REST API (GitHub public repos) and exports to CSV. |
| 2026-12-24 | [Scheduled Task From JSON](automations/scheduled-task-from-json/) | PowerShell | Registers or updates a Windows scheduled task from a JSON definition (idempotent). |
| 2026-12-24 | [Secret Scanner](automations/secret-scanner/) | PowerShell | Scans files for secret-like patterns (keys, tokens, passwords) and reports findings. |
| 2026-12-24 | [SSH Config Audit](automations/ssh-config-audit/) | Bash | Audits sshd_config against a hardening baseline and prints pass/fail per rule. |
| 2026-12-24 | [Structured Logger](automations/structured-logger/) | PowerShell | PowerShell module with Write-StructuredLog, levels, JSON lines and size-based rotation. |
| 2026-12-24 | [System Health Snapshot](automations/system-health-snapshot/) | Python | Captures CPU, memory and disk usage into a JSON snapshot. |
| 2026-12-24 | [Systemd Timer Service](automations/systemd-timer-service/) | Ansible | Deploys a script as a systemd service with a timer. |
| 2026-12-24 | [Templated Config](automations/templated-config/) | Ansible | Renders an app config from a Jinja2 template with per-environment variables. |
| 2026-12-24 | [Typed Env Config](automations/typed-env-config/) | TypeScript | Loads config from environment variables with typed validation and redacted logging. |
| 2026-12-24 | [YAML Driven Files](automations/yaml-driven-files/) | Terraform | Reads a YAML file with yamldecode and creates one env file per service with for_each. |
| 2026-12-20 | [CSV to JSON](automations/csv-to-json/) | PowerShell | Converts a CSV file to JSON, with optional column filtering. |
| 2026-12-20 | [jq JSON Report](automations/jq-json-report/) | Bash | Turns a JSON array into a readable summary table using jq. |
| 2026-12-20 | [JSON Config Validator](automations/json-config-validator/) | TypeScript | Validates JSON config files against a schema and lists every error. |
| 2026-12-20 | [Naming Module](automations/naming-module/) | Terraform | Reusable module that builds consistent resource names (prefix-env-random) with input validation. |
| 2026-12-20 | [Port Checker](automations/port-checker/) | Bash | Checks host:port pairs with a timeout and prints an open/closed table. |
| 2026-12-20 | [User Management](automations/user-management/) | Ansible | Creates or removes users from a vars list, with a handler on change. |
| 2026-12-20 | [YAML Config Merge](automations/yaml-config-merge/) | Python | Deep-merges a base YAML config with an environment override and prints the result. |
| 2026-12-16 | [Semver Bump](automations/semver-bump/) | TypeScript | Bumps major/minor/patch in a version string or package.json. |
| 2026-12-16 | [URL Check Retry](automations/url-check-retry/) | Python | Checks a list of URLs with retry and backoff; exits non-zero if any stays down. |
| 2026-12-15 | [Base Packages](automations/base-packages/) | Ansible | Installs a list of base packages on the target host from a vars file. |
| 2026-12-15 | [Folder Backup Rotate](automations/folder-backup-rotate/) | Bash | Creates a timestamped tar.gz of a folder and keeps only the last N backups. |
| 2026-12-15 | [Local File Inventory](automations/local-file-inventory/) | Terraform | Generates an Ansible inventory file from input variables using the local provider. |
| 2026-12-15 | [Service Watchdog](automations/service-watchdog/) | PowerShell | Checks a list of Windows services and starts the stopped ones (supports -WhatIf). |
| 2026-12-13 | [Disk Space Report](automations/disk-space-report/) | PowerShell | Lists drives whose free space is below a threshold (default 15%). |
| 2026-12-13 | [Env File Validator](automations/env-file-validator/) | TypeScript | Checks a .env file against a list of required keys and reports missing or empty ones. |
| 2026-12-13 | [Log Level Counter](automations/log-level-counter/) | Python | Counts log lines by level (INFO/WARN/ERROR) in a log file and prints a summary. |
<!-- INDEX:END -->

## Add today's automation

```shell
python scripts/new_automation.py "Disk Space Report" --lang powershell
python scripts/build_index.py
```

## Local setup

```shell
python -m venv .venv
# Windows: .venv\Scripts\Activate.ps1, Linux and macOS: source .venv/bin/activate
pip install -r requirements-dev.txt
npm ci
python -m pytest
```

## License

[MIT](LICENSE)
