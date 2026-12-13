from pathlib import Path

import pytest

import build_index
from build_index import (
    Automation,
    MetadataError,
    load_automations,
    main,
    parse_front_matter,
    render_table,
    update_readme,
)

README = "# Title\n\n<!-- INDEX:START -->\nold\n<!-- INDEX:END -->\n\nfooter\n"


def add_automation(
    root: Path, folder: str, language: str = "Python", day: str = "2026-12-14"
) -> None:
    path = root / "automations" / folder
    path.mkdir(parents=True)
    path.joinpath("README.md").write_text(
        f"---\nname: Demo\ndate: {day}\nlanguage: {language}\nsummary: Does things.\n---\n",
        encoding="utf-8",
    )


def make_item(**overrides: str) -> Automation:
    values = {
        "date": "2026-12-14",
        "slug": "demo",
        "name": "Demo",
        "language": "Python",
        "summary": "Does things.",
    }
    return Automation(**(values | overrides))


@pytest.fixture
def repo(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Path:
    monkeypatch.setattr(build_index, "ROOT", tmp_path)
    tmp_path.joinpath("README.md").write_text(README, encoding="utf-8")
    add_automation(tmp_path, "demo")
    return tmp_path


def test_parses_front_matter() -> None:
    text = "---\nname: Demo\ndate: 2026-12-14\nlanguage: Python\nsummary: Checks host:port pairs.\n---\nbody: no\n"
    assert parse_front_matter(text, "x") == {
        "name": "Demo",
        "date": "2026-12-14",
        "language": "Python",
        "summary": "Checks host:port pairs.",
    }


def test_parses_crlf_front_matter() -> None:
    text = "---\r\nname: Demo\r\ndate: 2026-12-14\r\nlanguage: Python\r\nsummary: Ok.\r\n---\r\n"
    assert parse_front_matter(text, "x")["summary"] == "Ok."


@pytest.mark.parametrize("summary_line", ["", "summary:\n"])
def test_missing_key_names_folder_and_key(summary_line: str) -> None:
    text = f"---\nname: Demo\ndate: 2026-12-14\nlanguage: Python\n{summary_line}---\n"
    with pytest.raises(MetadataError, match="demo.*summary"):
        parse_front_matter(text, "demo")


@pytest.mark.parametrize("text", ["# No front matter\n", "---\nname: Demo\n", ""])
def test_absent_or_unclosed_front_matter_is_reported(text: str) -> None:
    with pytest.raises(MetadataError, match="demo"):
        parse_front_matter(text, "demo")


def test_unknown_key_rejected() -> None:
    text = "---\nname: Demo\ndate: 2026-12-14\nlanguage: Python\nsummary: Ok.\nauthor: me\n---\n"
    with pytest.raises(MetadataError, match="author"):
        parse_front_matter(text, "x")


@pytest.mark.parametrize("folder", ["Disk-Report", "disk_report"])
def test_bad_folder_name_is_reported(
    repo: Path, capsys: pytest.CaptureFixture[str], folder: str
) -> None:
    add_automation(repo, folder)
    assert main([]) == 2
    error = capsys.readouterr().err
    assert error.startswith("error: ")
    assert folder in error


def test_bad_date_is_reported(tmp_path: Path) -> None:
    add_automation(tmp_path, "demo", day="2026-13-45")
    with pytest.raises(MetadataError, match="demo.*2026-13-45"):
        load_automations(tmp_path)


def test_missing_readme_is_reported(tmp_path: Path) -> None:
    (tmp_path / "automations" / "demo").mkdir(parents=True)
    with pytest.raises(MetadataError, match="demo.*README.md"):
        load_automations(tmp_path)


def test_unknown_language_rejected(tmp_path: Path) -> None:
    add_automation(tmp_path, "demo", language="Go")
    with pytest.raises(MetadataError, match="demo.*Go"):
        load_automations(tmp_path)


def test_missing_automations_folder_is_empty(tmp_path: Path) -> None:
    assert load_automations(tmp_path) == []


def test_sorted_newest_first_then_slug(tmp_path: Path) -> None:
    add_automation(tmp_path, "b", day="2026-12-13")
    add_automation(tmp_path, "a", day="2026-12-13")
    add_automation(tmp_path, "z", day="2026-12-12")
    assert [item.slug for item in load_automations(tmp_path)] == ["a", "b", "z"]


def test_table_links_to_folder() -> None:
    assert render_table([make_item()]).splitlines() == [
        "| Date | Automation | Language | What it does |",
        "|---|---|---|---|",
        "| 2026-12-14 | [Demo](automations/demo/) | Python | Does things. |",
    ]


def test_pipe_in_summary_escaped() -> None:
    assert r"Runs a \| b." in render_table([make_item(summary="Runs a | b.")])


def test_empty_list_renders_placeholder() -> None:
    assert render_table([]) == "_No automations yet._"


def test_update_readme_replaces_between_markers() -> None:
    result = update_readme(README, r"new \1 table")
    assert result == README.replace("old", r"new \1 table")


def test_update_readme_without_markers_raises() -> None:
    with pytest.raises(MetadataError, match="INDEX:START"):
        update_readme("# Title\n", "table")


def test_check_mode_returns_1_when_stale(repo: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert main(["--check"]) == 1
    assert "Run: python scripts/build_index.py" in capsys.readouterr().out
    assert repo.joinpath("README.md").read_text(encoding="utf-8") == README


def test_check_mode_returns_0_when_current(repo: Path) -> None:
    assert main([]) == 0
    assert main(["--check"]) == 0
    assert "automations/demo/" in repo.joinpath("README.md").read_text(encoding="utf-8")
