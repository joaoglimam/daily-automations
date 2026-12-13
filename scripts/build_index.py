"""Render the README index table from the front matter of every automation."""

import argparse
import re
import sys
from dataclasses import dataclass
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LANGUAGES = {
    "powershell": "PowerShell",
    "python": "Python",
    "typescript": "TypeScript",
    "bash": "Bash",
    "terraform": "Terraform",
    "ansible": "Ansible",
}
KEYS = ("name", "language", "summary")
FOLDER_PATTERN = re.compile(r"^(\d{4}-\d{2}-\d{2})-([a-z0-9]+(?:-[a-z0-9]+)*)$")
START = "<!-- INDEX:START -->"
END = "<!-- INDEX:END -->"


class MetadataError(ValueError):
    """An automation folder or a README does not follow the repository conventions."""


@dataclass(frozen=True)
class Automation:
    date: str
    slug: str
    name: str
    language: str
    summary: str
    folder: str


def parse_front_matter(text: str, source: str) -> dict[str, str]:
    """Return the `key: value` pairs between the first two `---` lines."""
    lines = [line.strip() for line in text.splitlines()]
    if not lines or lines[0] != "---" or "---" not in lines[1:]:
        raise MetadataError(f"{source}: README.md must start with front matter between --- lines")

    values: dict[str, str] = {}
    for line in lines[1 : lines.index("---", 1)]:
        key, _, value = line.partition(":")
        if key and key not in KEYS:
            raise MetadataError(f"{source}: unknown front matter key '{key}'")
        values[key] = value.strip()
    values.pop("", None)

    for key in KEYS:
        if not values.get(key):
            raise MetadataError(f"{source}: missing front matter key '{key}'")
    return values


def load_automation(path: Path) -> Automation:
    match = FOLDER_PATTERN.match(path.name)
    if not match:
        raise MetadataError(f"{path.name}: folder name must look like YYYY-MM-DD-slug")
    day, slug = match.groups()
    try:
        date.fromisoformat(day)
    except ValueError as error:
        raise MetadataError(f"{path.name}: '{day}' is not a valid date") from error

    readme = path / "README.md"
    if not readme.is_file():
        raise MetadataError(f"{path.name}: missing README.md")
    # utf-8-sig also accepts the BOM that some Windows editors add.
    values = parse_front_matter(readme.read_text(encoding="utf-8-sig"), path.name)
    if values["language"] not in LANGUAGES.values():
        raise MetadataError(f"{path.name}: unknown language '{values['language']}'")
    return Automation(date=day, slug=slug, folder=path.name, **values)


def load_automations(root: Path) -> list[Automation]:
    """Load every automation, newest first, then by slug."""
    folder = root / "automations"
    if not folder.is_dir():
        return []
    items = [load_automation(path) for path in folder.iterdir() if path.is_dir()]
    items.sort(key=lambda item: item.slug)
    items.sort(key=lambda item: item.date, reverse=True)
    return items


def escape_cell(text: str) -> str:
    return text.replace("|", r"\|")


def render_table(items: list[Automation]) -> str:
    if not items:
        return "_No automations yet._"
    rows = ["| Date | Automation | Language | What it does |", "|---|---|---|---|"]
    for item in items:
        link = f"[{escape_cell(item.name)}](automations/{item.folder}/)"
        rows.append(f"| {item.date} | {link} | {item.language} | {escape_cell(item.summary)} |")
    return "\n".join(rows)


def update_readme(readme: str, table: str) -> str:
    """Replace whatever is between the index markers with the table."""
    before, start, rest = readme.partition(START)
    _, end, after = rest.partition(END)
    if not start or not end:
        raise MetadataError(f"README.md: markers {START} and {END} not found")
    return f"{before}{START}\n{table}\n{END}{after}"


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if the index is out of date")
    args = parser.parse_args(argv)

    readme = ROOT / "README.md"
    current = readme.read_text(encoding="utf-8")
    try:
        updated = update_readme(current, render_table(load_automations(ROOT)))
    except MetadataError as error:
        print(f"error: {error}", file=sys.stderr)
        return 2

    if args.check:
        if updated != current:
            print("README index is out of date. Run: python scripts/build_index.py")
            return 1
        return 0
    readme.write_text(updated, encoding="utf-8", newline="\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
