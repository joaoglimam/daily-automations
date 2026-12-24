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

# Fake application log, test-only values.
LOG = """\
2026-12-24 10:00:01 INFO  Request done in 120 ms
2026-12-24 10:00:05 ERROR Timeout after 30 s calling db-01.example.com
2026-12-24 10:00:09 ERROR Timeout after 45 s calling db-01.example.com
2026-12-24 10:05:00 WARN  Slow response: 900 ms
2026-12-24T10:59:59Z ERROR Payment 1042 failed: card declined
2026-12-24 11:00:00 INFO  Request done in 80 ms
2026-12-24 11:30:00 ERROR Timeout after 30 s calling db-01.example.com
this line has no timestamp
2026-12-24 11:45:00 INFO  Request done in 95 ms
"""


@pytest.fixture
def log_file(tmp_path: Path) -> Path:
    path = tmp_path / "app.log"
    path.write_text(LOG, encoding="utf-8")
    return path


def run(capsys: pytest.CaptureFixture[str], *args: str) -> tuple[int, str, str]:
    code = automation.main(list(args))
    out, err = capsys.readouterr()
    return code, out, err


def test_parse_line_reads_both_timestamp_styles() -> None:
    entry = automation.parse_line("2026-12-24T10:59:59Z ERROR Payment failed")
    assert entry is not None
    assert (entry.time.hour, entry.level, entry.message) == (10, "ERROR", "Payment failed")
    assert automation.parse_line("2026-12-24 10:00:01 INFO  ok").level == "INFO"
    assert automation.parse_line("no timestamp here") is None


def test_normalize_groups_messages_that_only_differ_in_numbers() -> None:
    assert (
        automation.normalize("Timeout after 30 s calling db-01")
        == "Timeout after <n> s calling db-<n>"
    )
    assert automation.normalize("Payment 1042 failed") == "Payment <n> failed"


def test_top_lists_the_most_common_errors_first(
    capsys: pytest.CaptureFixture[str], log_file: Path
) -> None:
    code, out, err = run(capsys, "top", str(log_file))
    assert code == 0
    assert out.splitlines() == [
        "COUNT  MESSAGE",
        "    3  Timeout after <n> s calling db-<n>.example.com",
        "    1  Payment <n> failed: card declined",
    ]
    assert "skipped 1 line(s) without a timestamp and level" in err


def test_top_limits_the_rows_and_accepts_another_level(
    capsys: pytest.CaptureFixture[str], log_file: Path
) -> None:
    code, out, _ = run(capsys, "top", str(log_file), "--limit", "1", "--level", "info")
    assert code == 0
    assert out.splitlines() == ["COUNT  MESSAGE", "    3  Request done in <n> ms"]


def test_timeline_shows_the_error_rate_per_hour(
    capsys: pytest.CaptureFixture[str], log_file: Path
) -> None:
    code, out, _ = run(capsys, "timeline", str(log_file))
    assert code == 0
    assert out.splitlines() == [
        "PERIOD            TOTAL  ERRORS   RATE",
        "2026-12-24 10:00      5       3  60.0%  ######",
        "2026-12-24 11:00      3       1  33.3%  ###",
    ]


def test_timeline_by_minute(capsys: pytest.CaptureFixture[str], log_file: Path) -> None:
    code, out, _ = run(capsys, "timeline", str(log_file), "--every", "minute")
    assert code == 0
    lines = out.splitlines()
    assert lines[1] == "2026-12-24 10:00      3       2  66.7%  #######"
    assert len(lines) == 1 + 6


def test_reads_standard_input(
    capsys: pytest.CaptureFixture[str], monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr("sys.stdin", __import__("io").StringIO(LOG))
    code, out, _ = run(capsys, "top", "-")
    assert code == 0
    assert "Timeout after" in out


def test_no_matching_entries_is_not_an_error(
    capsys: pytest.CaptureFixture[str], tmp_path: Path
) -> None:
    path = tmp_path / "quiet.log"
    path.write_text("2026-12-24 10:00:01 INFO  all good\n", encoding="utf-8")
    code, out, _ = run(capsys, "top", str(path))
    assert (code, out) == (0, "no ERROR entries\n")


def test_missing_file_exits_with_2(capsys: pytest.CaptureFixture[str], tmp_path: Path) -> None:
    with pytest.raises(SystemExit) as exit_info:
        automation.main(["top", str(tmp_path / "missing.log")])
    assert exit_info.value.code == 2
    assert "missing.log" in capsys.readouterr().err


@pytest.mark.parametrize(
    "args",
    [
        [],
        ["nope", "app.log"],
        ["top", "app.log", "--limit", "0"],
        ["timeline", "app.log", "--every", "day"],
    ],
)
def test_wrong_arguments_exit_with_2(args: list[str]) -> None:
    with pytest.raises(SystemExit) as exit_info:
        automation.main(args)
    assert exit_info.value.code == 2
