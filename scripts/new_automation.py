"""Create today's automation folder from a language template."""

import argparse
import re
import shutil
import sys
import unicodedata
from datetime import date
from pathlib import Path

from build_index import LANGUAGES, ROOT

TEMPLATES = ROOT / "templates"
# Left behind when someone runs a template in place.
IGNORED = shutil.ignore_patterns("__pycache__", ".terraform*", "*.tfstate*")


def slugify(text: str) -> str:
    """Turn a title into ASCII kebab-case: 'Relatório de Disco' -> 'relatorio-de-disco'."""
    ascii_text = unicodedata.normalize("NFKD", text).encode("ascii", "ignore").decode()
    slug = re.sub(r"[^a-z0-9]+", "-", ascii_text.lower()).strip("-")
    if not slug:
        raise ValueError(f"title '{text}' has no letters or digits to build a slug from")
    return slug


def create_automation(root: Path, title: str, language: str, day: date) -> Path:
    """Copy the language template to a new folder and fill in the placeholders."""
    if language not in LANGUAGES:
        raise ValueError(f"unknown language '{language}' (use one of: {', '.join(LANGUAGES)})")
    slug = slugify(title)
    values = {
        "__NAME__": " ".join(title.split()),
        "__SLUG__": slug,
        "__DATE__": day.isoformat(),
        "__LANGUAGE__": LANGUAGES[language],
    }
    target = root / "automations" / f"{day.isoformat()}-{slug}"
    if target.exists():
        raise FileExistsError(f"{target} already exists")
    shutil.copytree(TEMPLATES / language, target, ignore=IGNORED)

    placeholder = re.compile("|".join(values))
    for path in target.rglob("*"):
        if path.is_file():
            text = path.read_text(encoding="utf-8")
            # One pass, so a title that contains a placeholder is kept as typed.
            text = placeholder.sub(lambda match: values[match.group()], text)
            path.write_text(text, encoding="utf-8", newline="\n")
    return target


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("title", help='for example "Disk Space Report"')
    parser.add_argument("--lang", required=True, choices=LANGUAGES)
    parser.add_argument("--date", type=date.fromisoformat, default=date.today(), help="YYYY-MM-DD")
    parser.add_argument("--root", type=Path, default=ROOT, help="write somewhere else (used in CI)")
    args = parser.parse_args(argv)
    try:
        print(create_automation(args.root, args.title, args.lang, args.date))
    except (ValueError, FileExistsError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
