"""Check when the TLS certificate of each host expires, and warn when it is close."""

import argparse
import re
import socket
import ssl
import sys
from collections.abc import Callable
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from datetime import UTC, datetime
from pathlib import Path

TARGET = re.compile(r"^(?P<host>[A-Za-z0-9.-]+)(?::(?P<port>\d+))?$")
Fetch = Callable[[str, int, float], datetime]


@dataclass(frozen=True)
class Limits:
    warn: int = 30
    crit: int = 7


@dataclass(frozen=True)
class Result:
    host: str
    port: int
    status: str  # OK, WARN, CRIT or ERROR
    days_left: int | None = None
    expires: datetime | None = None
    detail: str = ""


def parse_target(text: str) -> tuple[str, int]:
    """'host' or 'host:port' -> (host, port). Raises ValueError for anything else."""
    match = TARGET.match(text.strip())
    if not match:
        raise ValueError(f"not a host or host:port: {text!r}")
    port = int(match["port"] or 443)
    if not 1 <= port <= 65535:
        raise ValueError(f"port out of range: {text!r}")
    return match["host"], port


def expiry_from_cert(cert: dict) -> datetime:
    """Read notAfter ('Jun  1 12:00:00 2027 GMT') from a certificate returned by getpeercert()."""
    return datetime.fromtimestamp(ssl.cert_time_to_seconds(cert["notAfter"]), tz=UTC)


def fetch_expiry(host: str, port: int, timeout: float) -> datetime:
    """Open a verified TLS connection and return the expiry date of the server certificate."""
    # The default context checks the chain and the host name, as a browser does.
    context = ssl.create_default_context()
    with (
        socket.create_connection((host, port), timeout=timeout) as raw,
        context.wrap_socket(raw, server_hostname=host) as tls,
    ):
        return expiry_from_cert(tls.getpeercert() or {})


def describe(error: OSError) -> str:
    verify_message = getattr(error, "verify_message", None)
    if verify_message:
        return f"certificate verify failed: {verify_message}"
    return error.strerror or str(error) or type(error).__name__


def check(
    host: str, port: int, limits: Limits, now: datetime, fetch: Fetch, timeout: float
) -> Result:
    try:
        expires = fetch(host, port, timeout)
    except OSError as error:  # Also covers ssl.SSLError, socket.gaierror and TimeoutError.
        return Result(host, port, "ERROR", detail=describe(error))
    days_left = (expires - now).days
    status = "CRIT" if days_left < limits.crit else "WARN" if days_left < limits.warn else "OK"
    return Result(host, port, status, days_left, expires)


def format_result(result: Result) -> str:
    days = "-" if result.days_left is None else str(result.days_left)
    expires = result.expires.strftime("%Y-%m-%d") if result.expires else "-"
    line = f"{result.status:<6}  {days:>4}  {expires:<10}  {result.host}:{result.port}"
    return f"{line}  ({result.detail})" if result.detail else line


def read_targets(path: Path) -> list[str]:
    lines = (line.strip() for line in path.read_text(encoding="utf-8").splitlines())
    return [line for line in lines if line and not line.startswith("#")]


def main(
    argv: list[str] | None = None, fetch: Fetch = fetch_expiry, now: datetime | None = None
) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("targets", nargs="*", metavar="HOST[:PORT]", help="port defaults to 443")
    parser.add_argument("--file", type=Path, help="text file with one HOST[:PORT] per line")
    parser.add_argument(
        "--warn", type=int, default=30, help="WARN under this many days (default: 30)"
    )
    parser.add_argument(
        "--crit", type=int, default=7, help="CRIT under this many days (default: 7)"
    )
    parser.add_argument("--timeout", type=float, default=5.0, help="seconds per host (default: 5)")
    args = parser.parse_args(argv)
    if not 0 <= args.crit <= args.warn:
        parser.error("--crit must be 0 or more and not above --warn")
    try:
        texts = args.targets + (read_targets(args.file) if args.file else [])
        targets = [parse_target(text) for text in texts]
    except (OSError, ValueError) as error:
        parser.error(str(error))
    if not targets:
        parser.error("give at least one host")

    limits = Limits(args.warn, args.crit)
    when = now or datetime.now(UTC)
    # Network waits dominate, so threads check the hosts at the same time; map keeps the order.
    with ThreadPoolExecutor(max_workers=min(16, len(targets))) as pool:
        results = list(
            pool.map(lambda target: check(*target, limits, when, fetch, args.timeout), targets)
        )

    print(f"{'STATUS':<6}  {'DAYS':>4}  {'EXPIRES':<10}  HOST")
    for result in results:
        print(format_result(result))
    return 0 if all(result.status == "OK" for result in results) else 1


if __name__ == "__main__":
    sys.exit(main())
