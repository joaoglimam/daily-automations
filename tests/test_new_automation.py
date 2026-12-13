import re
from datetime import date
from pathlib import Path

import pytest

from build_index import parse_front_matter
from new_automation import LANGUAGES, create_automation, main, slugify

DAY = date(2026, 12, 14)


@pytest.mark.parametrize(
    ("title", "slug"),
    [
        ("Relatório de Disco", "relatorio-de-disco"),
        ("  CI/CD: step #2!  ", "ci-cd-step-2"),
        ("disk-space-report", "disk-space-report"),
    ],
)
def test_slugify_accents(title: str, slug: str) -> None:
    assert slugify(title) == slug


@pytest.mark.parametrize("title", ["", "  ", "!!!"])
def test_slugify_empty_raises(title: str) -> None:
    with pytest.raises(ValueError, match="title"):
        slugify(title)


def test_creates_folder_with_filled_readme(tmp_path: Path) -> None:
    folder = create_automation(tmp_path, "Disk Space Report", "powershell", DAY)
    assert folder == tmp_path / "automations" / "disk-space-report"
    assert folder.joinpath("script.ps1").is_file()
    readme = folder.joinpath("README.md").read_text(encoding="utf-8")
    assert parse_front_matter(readme, folder.name) == {
        "name": "Disk Space Report",
        "date": "2026-12-14",
        "language": "PowerShell",
        "summary": "TODO",
    }


@pytest.mark.parametrize("language", LANGUAGES)
def test_every_language_renders_without_placeholders(tmp_path: Path, language: str) -> None:
    folder = create_automation(tmp_path, "Demo", language, DAY)
    files = [path for path in folder.rglob("*") if path.is_file()]
    assert len(files) >= 3
    for path in files:
        content = path.read_bytes()
        assert not re.search(rb"__(NAME|SLUG|DATE|LANGUAGE)__", content), path
        assert b"\r" not in content, path


def test_title_is_not_expanded_twice(tmp_path: Path) -> None:
    folder = create_automation(tmp_path, "About __DATE__", "python", DAY)
    assert "name: About __DATE__\n" in folder.joinpath("README.md").read_text(encoding="utf-8")


def test_existing_folder_not_overwritten(tmp_path: Path) -> None:
    folder = create_automation(tmp_path, "Demo", "python", DAY)
    folder.joinpath("main.py").write_text("# edited\n", encoding="utf-8")
    with pytest.raises(FileExistsError):
        create_automation(tmp_path, "Demo", "python", date(2026, 12, 15))
    assert folder.joinpath("main.py").read_text(encoding="utf-8") == "# edited\n"


def test_unknown_language_raises(tmp_path: Path) -> None:
    with pytest.raises(ValueError, match="go"):
        create_automation(tmp_path, "Demo", "go", DAY)


def test_root_option_writes_elsewhere(tmp_path: Path) -> None:
    args = ["Demo", "--lang", "bash", "--date", "2000-01-01", "--root", str(tmp_path)]
    assert main(args) == 0
    assert (tmp_path / "automations" / "demo" / "script.sh").is_file()


def test_cli_reports_existing_folder(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    args = ["Demo", "--lang", "bash", "--date", "2000-01-01", "--root", str(tmp_path)]
    main(args)
    assert main(args) == 2
    assert capsys.readouterr().err.startswith("error: ")
