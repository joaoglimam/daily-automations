"""Summarize an application log: the most common errors, or the error rate over time."""

import argparse
import re
import sys
from collections import Counter
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import datetime

# "2026-12-24 10:00:05 ERROR text" or "2026-12-24T10:00:05.123Z ERROR text".
LINE = re.compile(
    r"^(?P<date>\d{4}-\d{2}-\d{2})[ T](?P<time>\d{2}:\d{2}:\d{2})(?:\.\d+)?Z?"
    r"\s+(?P<level>[A-Z]+)\s+(?P<message>.*)$"
)
LEVELS = ("DEBUG", "INFO", "WARN", "WARNING", "ERROR", "CRITICAL")
ERROR_LEVELS = frozenset({"ERROR", "CRITICAL"})
BUCKETS = {"hour": "%Y-%m-%d %H:00", "minute": "%Y-%m-%d %H:%M"}


@dataclass(frozen=True)
class Entry:
    time: datetime
    level: str
    message: str


def parse_line(line: str) -> Entry | None:
    """Return the entry in one log line, or None when the line has no timestamp and level."""
    match = LINE.match(line.strip())
    if not match:
        return None
    time = datetime.fromisoformat(f"{match['date']} {match['time']}")
    return Entry(time, match["level"], match["message"].strip())


def parse_lines(lines: Iterable[str]) -> tuple[list[Entry], int]:
    """Parse every line; also return how many lines could not be read."""
    entries: list[Entry] = []
    skipped = 0
    for line in lines:
        if not line.strip():
            continue
        entry = parse_line(line)
        if entry is None:
            skipped += 1
        else:
            entries.append(entry)
    return entries, skipped


def normalize(message: str) -> str:
    """Replace numbers, so "Timeout after 30 s" and "Timeout after 45 s" count as one error."""
    return re.sub(r"\d+", "<n>", message)


def top_messages(entries: list[Entry], level: str, limit: int) -> list[str]:
    counts = Counter(normalize(entry.message) for entry in entries if entry.level == level)
    if not counts:
        return [f"no {level} entries"]
    # most_common keeps first-seen order for ties, so the output is stable.
    rows = [f"{count:>5}  {message}" for message, count in counts.most_common(limit)]
    return ["COUNT  MESSAGE", *rows]


def timeline(entries: list[Entry], every: str) -> list[str]:
    totals: Counter[str] = Counter()
    errors: Counter[str] = Counter()
    for entry in entries:
        period = entry.time.strftime(BUCKETS[every])
        totals[period] += 1
        errors[period] += entry.level in ERROR_LEVELS
    lines = [f"{'PERIOD':<16}  {'TOTAL':>5}  {'ERRORS':>6}  {'RATE':>5}"]
    for period in sorted(totals):
        rate = 100 * errors[period] / totals[period]
        bar = "#" * round(rate / 10)  # One # per 10%.
        rate_text = f"{rate:.1f}%"
        lines.append(
            f"{period:<16}  {totals[period]:>5}  {errors[period]:>6}  {rate_text:>5}  {bar}"
        )
    return lines


def positive_int(text: str) -> int:
    value = int(text)
    if value < 1:
        raise argparse.ArgumentTypeError("must be 1 or more")
    return value


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)

    top = commands.add_parser("top", help="most common messages of one level")
    top.add_argument("log", help="log file, or - for standard input")
    top.add_argument("--level", type=str.upper, choices=LEVELS, default="ERROR")
    top.add_argument("--limit", type=positive_int, default=10, help="rows to show (default: 10)")

    rate = commands.add_parser("timeline", help="error rate per hour or minute")
    rate.add_argument("log", help="log file, or - for standard input")
    rate.add_argument("--every", choices=BUCKETS, default="hour")
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        if args.log == "-":
            lines = sys.stdin.readlines()
        else:
            with open(args.log, encoding="utf-8", errors="replace") as file:
                lines = file.readlines()
    except OSError as error:
        parser.error(f"cannot read {args.log}: {error.strerror}")

    entries, skipped = parse_lines(lines)
    if skipped:
        print(f"warning: skipped {skipped} line(s) without a timestamp and level", file=sys.stderr)

    if args.command == "top":
        output = top_messages(entries, args.level, args.limit)
    else:
        output = timeline(entries, args.every) if entries else ["no entries"]
    print("\n".join(output))
    return 0


if __name__ == "__main__":
    sys.exit(main())
