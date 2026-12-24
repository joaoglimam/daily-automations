---
name: Cert Expiry Checker
date: 2026-12-24
language: Python
summary: Checks TLS certificate expiry for a list of hosts and warns under N days.
---

# Cert Expiry Checker

Python automation, 2026-12-24.

## Problem

An expired certificate takes a site or an API down at once, and it always seems to happen to
the one certificate that was renewed by hand. This script connects to each host, reads the
certificate the server really serves, and reports how many days are left, so renewals happen
weeks before the outage.

## How to run

Python 3.12, standard library only.

```bash
python automations/cert-expiry-checker/main.py www.example.com api.example.com:8443
python automations/cert-expiry-checker/main.py --file hosts.txt --warn 21 --crit 7
```

- Each target is `host` or `host:port` (default 443), on the command line or in `--file` (one per line, `#` comments).
- The connection is verified like a browser does (chain and host name), so a certificate that
  is expired, self-signed or for another name shows as `ERROR` with the reason.
- Status: `OK`, `WARN` under `--warn` days (30), `CRIT` under `--crit` days (7), or `ERROR`
  (verification, DNS, refused, timeout).
- Hosts are checked at the same time (up to 16 threads), each with a `--timeout` (5 seconds).
- Exit code: 0 when every host is `OK`, 1 otherwise, 2 for wrong arguments. A daily CI job or
  cron job can alert on exit code 1.

Run the tests (no network: the TLS connection is replaced by a fake):

```bash
python -m pytest automations/cert-expiry-checker
```

## Example output

```text
$ python main.py www.example.com api.example.com old.example.com expired.example.com down.example.com
STATUS  DAYS  EXPIRES     HOST
OK       158  2027-06-01  www.example.com:443
WARN      16  2027-01-10  api.example.com:443
CRIT       5  2026-12-30  old.example.com:443
ERROR      -  -           expired.example.com:443  (certificate verify failed: certificate has expired)
ERROR      -  -           down.example.com:443  (Connection refused)
$ echo $?
1
```

## What it shows

- `socket.create_connection` with a timeout, wrapped by `ssl.create_default_context()` with `server_hostname`.
- Reading `notAfter` from `getpeercert()` with `ssl.cert_time_to_seconds`, and `datetime` maths in UTC.
- One `except OSError` that covers TLS, DNS, refused and timeout errors, with readable messages.
- `ThreadPoolExecutor.map` to check many hosts at once while keeping the input order.
- Tests with an injected fetch function and `monkeypatch` on `socket`, so they never use the network.
