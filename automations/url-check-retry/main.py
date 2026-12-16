"""Check a list of URLs, retrying temporary failures with exponential backoff."""

import argparse
import ssl
import sys
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from http.client import HTTPException
from pathlib import Path
from urllib.parse import urlsplit


@dataclass(frozen=True)
class Result:
    url: str
    up: bool
    attempts: int
    detail: str


def validate_url(url: str) -> str:
    """Return the URL, or raise ValueError if it is not a usable http(s) address."""
    parts = urlsplit(url)
    _ = parts.port  # Reading the port raises ValueError when it is not a number.
    if parts.scheme not in ("http", "https") or not parts.hostname:
        raise ValueError(f"not an http(s) URL: {url}")
    if not url.isascii() or " " in url:
        raise ValueError(f"URL must be percent-encoded: {url}")
    return url


def read_urls(path: Path) -> list[str]:
    """Read one URL per line, ignoring blank lines and # comments."""
    lines = (line.strip() for line in path.read_text(encoding="utf-8").splitlines())
    return [line for line in lines if line and not line.startswith("#")]


def fetch_status(url: str, timeout: float) -> int:
    try:
        with urllib.request.urlopen(url, timeout=timeout) as response:
            return response.status
    except urllib.error.HTTPError as error:
        # urllib raises on 4xx/5xx, but the server did answer: that is a status, not a crash.
        with error:
            return error.code


def is_temporary(status: int) -> bool:
    """Rate limits and server errors may pass; a 404 will still be a 404 in two seconds."""
    return status == 429 or status >= 500


def check_url(url: str, retries: int, backoff: float, timeout: float) -> Result:
    """Try once plus up to `retries` times, doubling the wait after each failure."""
    attempt = 0
    while True:
        attempt += 1
        try:
            status = fetch_status(url, timeout)
        except (OSError, HTTPException) as error:  # DNS, refused, TLS, timeout, broken reply.
            reason = getattr(error, "reason", error)  # URLError wraps the real cause.
            up, detail = False, str(reason) or type(reason).__name__
            retry = not isinstance(reason, ssl.SSLCertVerificationError)
        else:
            up, retry, detail = status < 400, is_temporary(status), f"HTTP {status}"
        if up or not retry or attempt > retries:
            return Result(url, up, attempt, detail)
        time.sleep(backoff * 2 ** (attempt - 1))


def format_result(result: Result) -> str:
    state = "UP" if result.up else "DOWN"
    return f"{state:<4}  {result.attempts} attempt(s)  {result.url}  {result.detail}"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("urls", nargs="*", metavar="URL", help="URL to check")
    parser.add_argument("--file", type=Path, help="text file with one URL per line")
    parser.add_argument("--retries", type=int, default=2, help="extra attempts (default: 2)")
    parser.add_argument("--backoff", type=float, default=1.0, help="first wait in s (default: 1)")
    parser.add_argument("--timeout", type=float, default=5.0, help="seconds (default: 5)")
    args = parser.parse_args(argv)
    if args.retries < 0 or args.backoff < 0 or args.timeout <= 0:
        parser.error("--retries and --backoff cannot be negative; --timeout must be positive")
    try:
        urls = args.urls + (read_urls(args.file) if args.file else [])
        urls = [validate_url(url) for url in urls]
    except (OSError, ValueError) as error:
        parser.error(str(error))
    if not urls:
        parser.error("no URLs to check")

    all_up = True
    for url in urls:
        result = check_url(url, args.retries, args.backoff, args.timeout)
        print(format_result(result), flush=True)
        all_up = all_up and result.up
    return 0 if all_up else 1


if __name__ == "__main__":
    sys.exit(main())
