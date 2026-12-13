# Roadmap

Small, tested automations in six languages, **two a day when possible** (Monday to Saturday), one pull request each.
The source of truth is [`roadmap/calendar.csv`](roadmap/calendar.csv); this page is a readable view of it. Dates are targets: a missed slot simply slides to the next one.

## Daily pairs

| Day A (Mon, Thu) | Day B (Tue, Fri) | Day C (Wed, Sat) | Sun |
|---|---|---|---|
| PowerShell + Python | TypeScript + Bash | Terraform + Ansible | Off |

## Phases

| Dates | Phase | Automations | Outcome |
|---|---|---|---|
| 2026-12-14 → 2026-12-26 | Fundamentals | 1–24 | Files, parameters, functions, errors, data formats, logging and tests in every language |
| 2026-12-28 → 2027-01-09 | Intermediate | 25–48 | REST APIs, processes and scheduling, secrets and security basics, containers |
| 2027-01-11 → 2027-01-23 | Platform building blocks | 49–72 | Idempotency and state, observability, CI/CD and Git automation, cloud and VPS readiness |
| 2027-01-25 → 2027-01-30 | Platform + Jenkins | 73–84 | `devops-platform` repo: Jenkins, Prometheus and Grafana on the VPS, pipelines as code |
| 2027-02-01 → 2027-02-06 | Portfolio site | 85–96 | A TypeScript site that shows every automation, CI insights and live platform status |

## How each automation is tested

| Language | CI checks |
|---|---|
| PowerShell | PSScriptAnalyzer + Pester (windows-latest) |
| Python | ruff + pytest (ubuntu-latest) |
| TypeScript | tsc + eslint + vitest (ubuntu-latest) |
| Bash | shellcheck + bats (ubuntu-latest) |
| Terraform | fmt + validate + tflint + terraform test (ubuntu-latest) |
| Ansible | ansible-lint + syntax-check + run twice, 2nd run changed=0 (ubuntu-latest) |

From automation 73 on, Jenkins on the VPS runs the same suites as a second pipeline.

## Calendar

### Setup (2026-12-13)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 0 | 2026-12-13 (Sun) | All | `repo-setup` | Repo scaffold: README index, new-automation generator, templates for 6 languages, CI workflow. |

### Block 1 — Variables, input/output, files, parameters (2026-12-14 → 2026-12-16)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 1 | 2026-12-14 (Mon) | PowerShell | `disk-space-report` | Lists drives whose free space is below a threshold (default 15%). |
| 2 | 2026-12-14 (Mon) | Python | `log-level-counter` | Counts log lines by level (INFO/WARN/ERROR) in a log file and prints a summary. |
| 3 | 2026-12-15 (Tue) | TypeScript | `env-file-validator` | Checks a .env file against a list of required keys and reports missing or empty ones. |
| 4 | 2026-12-15 (Tue) | Bash | `folder-backup-rotate` | Creates a timestamped tar.gz of a folder and keeps only the last N backups. |
| 5 | 2026-12-16 (Wed) | Terraform | `local-file-inventory` | Generates an inventory file from input variables using the local provider. |
| 6 | 2026-12-16 (Wed) | Ansible | `base-packages` | Installs a list of base packages on the target host from a vars file. |

### Block 2 — Control flow, functions, error handling (2026-12-17 → 2026-12-19)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 7 | 2026-12-17 (Thu) | PowerShell | `service-watchdog` | Checks a list of Windows services and restarts stopped ones (supports -WhatIf). |
| 8 | 2026-12-17 (Thu) | Python | `url-check-retry` | Checks a list of URLs with retry and backoff; exits non-zero if any stays down. |
| 9 | 2026-12-18 (Fri) | TypeScript | `semver-bump` | Bumps major/minor/patch in a version string or package.json. |
| 10 | 2026-12-18 (Fri) | Bash | `port-checker` | Checks host:port pairs with a timeout and prints an open/closed table. |
| 11 | 2026-12-19 (Sat) | Terraform | `naming-module` | Reusable module that builds consistent resource names (prefix-env-random) with input validation. |
| 12 | 2026-12-19 (Sat) | Ansible | `user-management` | Creates or removes users from a vars list, with a handler on change. |

### Block 3 — Data formats (CSV, JSON, YAML) and config (2026-12-21 → 2026-12-23)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 13 | 2026-12-21 (Mon) | PowerShell | `csv-to-json` | Converts a CSV file to JSON, with optional column filtering. |
| 14 | 2026-12-21 (Mon) | Python | `yaml-config-merge` | Deep-merges a base YAML config with an environment override and prints the result. |
| 15 | 2026-12-22 (Tue) | TypeScript | `json-config-validator` | Validates JSON config files against a schema and lists every error. |
| 16 | 2026-12-22 (Tue) | Bash | `jq-json-report` | Turns a JSON array into a readable summary table using jq. |
| 17 | 2026-12-23 (Wed) | Terraform | `yaml-driven-files` | Reads a YAML file with yamldecode and creates one file per entry with for_each. |
| 18 | 2026-12-23 (Wed) | Ansible | `templated-config` | Renders an app config from a Jinja2 template with per-environment variables. |

### Block 4 — Logging, testing, exit codes, CLI design (2026-12-24 → 2026-12-26)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 19 | 2026-12-24 (Thu) | PowerShell | `structured-logger` | PowerShell module with Write-Log: levels, JSON lines and size-based rotation. |
| 20 | 2026-12-24 (Thu) | Python | `log-analyzer-cli` | CLI with subcommands that shows top errors and an error-rate timeline from logs. |
| 21 | 2026-12-25 (Fri) | TypeScript | `markdown-link-checker` | Finds broken relative links in Markdown files; exit code 1 on failures. |
| 22 | 2026-12-25 (Fri) | Bash | `bash-script-template` | Production-ready script template: usage, getopts, logging, trap and cleanup. |
| 23 | 2026-12-26 (Sat) | Terraform | `module-with-tests` | Small module covered by native terraform test files that assert its outputs. |
| 24 | 2026-12-26 (Sat) | Ansible | `host-smoke-tests` | Verifies a host's state (files, services, ports) with assert, stat and wait_for. |

### Block 5 — HTTP and REST APIs (2026-12-28 → 2026-12-30)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 25 | 2026-12-28 (Mon) | PowerShell | `rest-api-paginator` | Fetches all pages of a public REST API (GitHub public repos) and exports to CSV. |
| 26 | 2026-12-28 (Mon) | Python | `holiday-deploy-guard` | Checks a public holidays API and blocks a deploy (exit 1) on holidays. |
| 27 | 2026-12-29 (Tue) | TypeScript | `github-repo-stats` | Prints stars, forks and open issues for a list of public repos. |
| 28 | 2026-12-29 (Tue) | Bash | `endpoint-latency-table` | Hits a list of endpoints with curl and prints status code and latency. |
| 29 | 2026-12-30 (Wed) | Terraform | `http-ip-allowlist` | Pulls GitHub's published IP ranges with the http data source and writes an allowlist file. |
| 30 | 2026-12-30 (Wed) | Ansible | `api-health-gate` | Calls a health endpoint with the uri module and fails the play if unhealthy. |

### Block 6 — Processes, scheduling, system health (2026-12-31 → 2027-01-02)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 31 | 2026-12-31 (Thu) | PowerShell | `scheduled-task-from-json` | Registers or updates a Windows scheduled task from a JSON definition (idempotent). |
| 32 | 2026-12-31 (Thu) | Python | `system-health-snapshot` | Captures CPU, memory and disk usage into a JSON snapshot. |
| 33 | 2027-01-01 (Fri) | TypeScript | `parallel-command-runner` | Runs commands in parallel with a concurrency limit and collects exit codes. |
| 34 | 2027-01-01 (Fri) | Bash | `cron-installer` | Adds or updates a cron entry without creating duplicates. |
| 35 | 2027-01-02 (Sat) | Terraform | `docker-nginx` | Runs an nginx container with a port mapping using the docker provider. |
| 36 | 2027-01-02 (Sat) | Ansible | `systemd-timer-service` | Deploys a script as a systemd service with a timer. |

### Block 7 — Secrets, environment, security basics (2027-01-04 → 2027-01-06)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 37 | 2027-01-04 (Mon) | PowerShell | `secret-scanner` | Scans files for secret-like patterns (keys, tokens, passwords) and reports findings. |
| 38 | 2027-01-04 (Mon) | Python | `cert-expiry-checker` | Checks TLS certificate expiry for a list of hosts and warns under N days. |
| 39 | 2027-01-05 (Tue) | TypeScript | `typed-env-config` | Loads config from environment variables with typed validation and redacted logging. |
| 40 | 2027-01-05 (Tue) | Bash | `ssh-config-audit` | Audits sshd_config against a hardening baseline and prints pass/fail per rule. |
| 41 | 2027-01-06 (Wed) | Terraform | `sensitive-values` | Generates a random password and handles it with sensitive variables and outputs. |
| 42 | 2027-01-06 (Wed) | Ansible | `vault-encrypted-vars` | Uses ansible-vault encrypted variables (test-only vault password) in a play. |

### Block 8 — Containers (Docker) (2027-01-07 → 2027-01-09)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 43 | 2027-01-07 (Thu) | PowerShell | `docker-cleanup` | Removes stopped containers and dangling images older than N days via the docker CLI. |
| 44 | 2027-01-07 (Thu) | Python | `dockerfile-lint-lite` | Flags common Dockerfile issues: latest tag, no USER, apt cache not cleaned. |
| 45 | 2027-01-08 (Fri) | TypeScript | `health-api-container` | Tiny HTTP service with a /health endpoint, plus Dockerfile and HTTP tests. |
| 46 | 2027-01-08 (Fri) | Bash | `compose-wait-healthy` | Starts a compose stack and waits until all healthchecks pass, with a timeout. |
| 47 | 2027-01-09 (Sat) | Terraform | `docker-app-network` | Creates a docker network with an app container and a redis container. |
| 48 | 2027-01-09 (Sat) | Ansible | `docker-engine-role` | Installs Docker Engine and adds a user to the docker group. |

### Block 9 — Idempotency, state, reusable components (2027-01-11 → 2027-01-13)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 49 | 2027-01-11 (Mon) | PowerShell | `desired-state-file` | Test/Set pattern that enforces a file's content and reports drift. |
| 50 | 2027-01-11 (Mon) | Python | `state-diff-plan` | Compares desired and actual state (two JSON files) and prints a create/update/delete plan. |
| 51 | 2027-01-12 (Tue) | TypeScript | `config-drift-detector` | Compares a deployed JSON config with the version in git and reports drift. |
| 52 | 2027-01-12 (Tue) | Bash | `idempotent-setup` | Setup script that is safe to re-run (checks before each change). |
| 53 | 2027-01-13 (Wed) | Terraform | `workspaces-and-state` | Shows state handling with dev/prod workspaces and per-workspace variables. |
| 54 | 2027-01-13 (Wed) | Ansible | `reusable-role` | Turns the base-packages playbook into a reusable role with defaults and meta. |

### Block 10 — Observability (metrics, logs, alerts) (2027-01-14 → 2027-01-16)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 55 | 2027-01-14 (Thu) | PowerShell | `eventlog-error-report` | Summarizes Windows Event Log errors from the last 24h into an HTML report. |
| 56 | 2027-01-14 (Thu) | Python | `prometheus-dir-exporter` | Prometheus exporter that exposes directory sizes as metrics. |
| 57 | 2027-01-15 (Fri) | TypeScript | `uptime-monitor` | Checks URLs on an interval and writes a JSON status history. |
| 58 | 2027-01-15 (Fri) | Bash | `log-size-alert` | Finds oversized logs, rotates them and posts an alert to a webhook. |
| 59 | 2027-01-16 (Sat) | Terraform | `grafana-dashboard-as-code` | Generates a Grafana dashboard JSON from a template. |
| 60 | 2027-01-16 (Sat) | Ansible | `node-exporter-role` | Installs Prometheus node_exporter as a systemd service. |

### Block 11 — CI/CD and Git automation (2027-01-18 → 2027-01-20)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 61 | 2027-01-18 (Mon) | PowerShell | `release-notes-generator` | Builds release notes from conventional commits in git log. |
| 62 | 2027-01-18 (Mon) | Python | `stale-pr-reporter` | Lists stale issues and PRs through the GitHub API using a token. |
| 63 | 2027-01-19 (Tue) | TypeScript | `pr-summary-action` | Custom TypeScript GitHub Action that comments a CI summary on PRs (used by this repo). |
| 64 | 2027-01-19 (Tue) | Bash | `git-pre-commit-hooks` | Git hooks that lint staged files per language. |
| 65 | 2027-01-20 (Wed) | Terraform | `github-repo-as-code` | Manages repository settings and labels with the GitHub provider (mock provider in tests). |
| 66 | 2027-01-20 (Wed) | Ansible | `jenkins-install-role` | Installs Jenkins with Java and its package repository. |

### Block 12 — Cloud and VPS readiness (2027-01-21 → 2027-01-23)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 67 | 2027-01-21 (Thu) | PowerShell | `ssh-multi-host-runner` | Runs a command on several Linux hosts over SSH remoting and collects results. |
| 68 | 2027-01-21 (Thu) | Python | `free-tier-guard` | Checks a cloud inventory export (JSON) for resources outside free-tier limits. |
| 69 | 2027-01-22 (Fri) | TypeScript | `status-page-generator` | Generates a static status page from the uptime-monitor JSON. |
| 70 | 2027-01-22 (Fri) | Bash | `vps-bootstrap` | First-boot script for a fresh VPS: updates, firewall, fail2ban and swap. |
| 71 | 2027-01-23 (Sat) | Terraform | `cloud-vm-free-tier` | Free-tier cloud VM with networking (Oracle Cloud Always Free), validated with a mock provider. |
| 72 | 2027-01-23 (Sat) | Ansible | `vps-hardening-role` | Hardening role for the VPS: SSH, firewall, fail2ban, unattended upgrades. |

### Block 13 — Platform repo + Jenkins on the VPS (2027-01-25 → 2027-01-27)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 73 | 2027-01-25 (Mon) | PowerShell | `jenkins-api-client` | PowerShell module to trigger Jenkins jobs and read their status via REST. |
| 74 | 2027-01-25 (Mon) | Python | `platform-cli` | CLI that lists every automation in the repo and runs one by name (entrypoint for Jenkins). |
| 75 | 2027-01-26 (Tue) | TypeScript | `jenkinsfile-generator` | Generates a Jenkinsfile per automation from its metadata. |
| 76 | 2027-01-26 (Tue) | Bash | `jenkins-config-backup` | Backs up Jenkins config (jobs, plugin list) to a dated tarball. |
| 77 | 2027-01-27 (Wed) | Terraform | `platform-docker-stack` | Jenkins, Prometheus and Grafana containers for the VPS with the docker provider. |
| 78 | 2027-01-27 (Wed) | Ansible | `platform-deploy` | Deploys the platform stack to the VPS using the earlier roles. |

### Block 14 — Jenkins pipelines and platform operations (2027-01-28 → 2027-01-30)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 79 | 2027-01-28 (Thu) | PowerShell | `pipeline-weekly-report` | Pulls Jenkins build results and builds a weekly report. |
| 80 | 2027-01-28 (Thu) | Python | `jenkins-metrics-exporter` | Exports Jenkins build metrics to Prometheus. |
| 81 | 2027-01-29 (Fri) | TypeScript | `github-webhook-receiver` | Receives GitHub webhooks, verifies the signature and triggers Jenkins. |
| 82 | 2027-01-29 (Fri) | Bash | `platform-smoke-tests` | End-to-end smoke tests of the platform after a deploy. |
| 83 | 2027-01-30 (Sat) | Terraform | `platform-environments` | dev/prod variants of the platform stack with different sizes. |
| 84 | 2027-01-30 (Sat) | Ansible | `jenkins-casc` | Configures Jenkins as code (plugins, jobs, credentials placeholders) with JCasC. |

### Block 15 — Portfolio site: build and hosting (2027-02-01 → 2027-02-03)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 85 | 2027-02-01 (Mon) | PowerShell | `portfolio-data-export` | Exports every automation's README metadata to JSON for the site. |
| 86 | 2027-02-01 (Mon) | Python | `readme-quality-gate` | Scores each automation README and fails CI under a minimum score. |
| 87 | 2027-02-02 (Tue) | TypeScript | `portfolio-site` | Static portfolio site that lists all automations from the exported JSON. |
| 88 | 2027-02-02 (Tue) | Bash | `site-deploy` | Builds the site and deploys it to the VPS with rsync. |
| 89 | 2027-02-03 (Wed) | Terraform | `site-hosting-as-code` | Site hosting project as code with the Vercel provider. |
| 90 | 2027-02-03 (Wed) | Ansible | `nginx-site-role` | Serves the site from the VPS with nginx and TLS (certbot). |

### Block 16 — Portfolio site: live data and final integration (2027-02-04 → 2027-02-06)

| No | Date | Language | Automation | What it does |
|---|---|---|---|---|
| 91 | 2027-02-04 (Thu) | PowerShell | `contribution-summary` | Summarizes the 16 weeks (automations per language, tests, CI runs) into JSON for the site. |
| 92 | 2027-02-04 (Thu) | Python | `ci-insights` | Pulls GitHub Actions run history and computes success rate and duration. |
| 93 | 2027-02-05 (Fri) | TypeScript | `site-live-status` | Site page with live CI, Jenkins and uptime status. |
| 94 | 2027-02-05 (Fri) | Bash | `repo-health-audit` | Final audit: every automation has a README, tests and passing lint. |
| 95 | 2027-02-06 (Sat) | Terraform | `full-platform` | Root module composing the platform stack and site hosting, fully documented. |
| 96 | 2027-02-06 (Sat) | Ansible | `full-platform-playbook` | site.yml that runs every role end to end; final demo. |
