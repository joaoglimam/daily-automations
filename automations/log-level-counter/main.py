"""Count the lines of a log file by level (INFO, WARN, ERROR)."""

import argparse
import re
import sys
from collections.abc import Iterable
from pathlib import Path

LEVELS = ("INFO", "WARN", "ERROR")
# Whole uppercase words only, so "error" in a message or "ERRORS_TOTAL" does not count.
LEVEL_PATTERN = re.compile(r"\b(INFO|WARN(?:ING)?|ERROR)\b")


def find_level(line: str) -> str | None:
    """Return the first level in the line; later ones belong to the message."""
    match = LEVEL_PATTERN.search(line)
    if not match:
        return None
    return "WARN" if match[1] == "WARNING" else match[1]


def count_levels(lines: Iterable[str]) -> dict[str, int]:
    """Count lines per level. Lines without a level, such as stack traces, are ignored."""
    counts = dict.fromkeys(LEVELS, 0)
    for line in lines:
        level = find_level(line)
        if level:
            counts[level] += 1
    return counts


def format_summary(counts: dict[str, int]) -> str:
    return "\n".join(f"{level:<5}  {count}" for level, count in counts.items())


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path, help="log file to read")
    args = parser.parse_args(argv)
    try:
        # Reading line by line keeps memory use low, even for very large logs.
        with args.file.open(encoding="utf-8", errors="replace") as log:
            counts = count_levels(log)
    except OSError as error:
        print(f"error: cannot read {args.file}: {error.strerror}", file=sys.stderr)
        return 2
    print(format_summary(counts))
    return 0


if __name__ == "__main__":
    sys.exit(main())
