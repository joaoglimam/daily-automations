import importlib.util
import sys
from pathlib import Path

import pytest

# Every automation has a main.py, so load this one by path under a unique name.
PATH = Path(__file__).with_name("main.py")
SPEC = importlib.util.spec_from_file_location(f"{PATH.parent.name}.main", PATH)
assert SPEC and SPEC.loader
automation = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = automation
SPEC.loader.exec_module(automation)


LOG = """\
2026-01-05 10:00:00 INFO Service started
2026-01-05 10:00:01 WARN Disk usage at 81%
2026-01-05 10:00:02 INFO Retrying after ERROR from api.example.com
2026-01-05 10:00:03 [ERROR] Connection refused
    at connect (client.example:42)

2026-01-05 10:00:04 WARNING Slow response
"""


@pytest.fixture
def log_file(tmp_path: Path) -> Path:
    path = tmp_path / "app.log"
    path.write_text(LOG, encoding="utf-8")
    return path


@pytest.mark.parametrize(
    ("line", "level"),
    [
        ("10:00 INFO Started", "INFO"),
        ("10:00 [ERROR] Failed", "ERROR"),
        ("level=WARN msg=slow", "WARN"),
        ("10:00 WARNING Slow", "WARN"),
        ("10:00 INFO Recovered from ERROR", "INFO"),
        ("10:00 ERRORS_TOTAL 3", None),
        ("no error here", None),
        ("", None),
    ],
)
def test_find_level(line: str, level: str | None) -> None:
    assert automation.find_level(line) == level


def test_count_levels() -> None:
    assert automation.count_levels(LOG.splitlines()) == {"INFO": 2, "WARN": 2, "ERROR": 1}


def test_levels_without_lines_are_zero() -> None:
    assert automation.count_levels([]) == {"INFO": 0, "WARN": 0, "ERROR": 0}


def test_main_prints_summary(log_file: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert automation.main([str(log_file)]) == 0
    assert capsys.readouterr().out == "INFO   2\nWARN   2\nERROR  1\n"


def test_invalid_bytes_do_not_stop_the_count(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    path = tmp_path / "latin1.log"
    path.write_bytes(b"INFO caf\xe9\nERROR x\n")
    assert automation.main([str(path)]) == 0
    assert "ERROR  1" in capsys.readouterr().out


def test_missing_file_returns_2(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    assert automation.main([str(tmp_path / "missing.log")]) == 2
    assert capsys.readouterr().err.startswith("error: ")
