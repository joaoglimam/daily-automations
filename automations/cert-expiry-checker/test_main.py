import importlib.util
import socket
import ssl
import sys
from datetime import UTC, datetime
from pathlib import Path

import pytest

# Every automation has a main.py, so load this one by path under a unique name.
PATH = Path(__file__).with_name("main.py")
SPEC = importlib.util.spec_from_file_location(f"{PATH.parent.name}.main", PATH)
assert SPEC and SPEC.loader
automation = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = automation
SPEC.loader.exec_module(automation)

NOW = datetime(2026, 12, 24, 12, 0, tzinfo=UTC)

# Fake expiry dates per host, test-only values. An exception stands for a failed connection.
EXPIRES: dict[str, datetime | Exception] = {
    "www.example.com": datetime(2027, 6, 1, tzinfo=UTC),
    "api.example.com": datetime(2027, 1, 10, tzinfo=UTC),
    "old.example.com": datetime(2026, 12, 30, tzinfo=UTC),
    "expired.example.com": ssl.SSLCertVerificationError(
        1, "certificate verify failed: certificate has expired"
    ),
    "down.example.com": ConnectionRefusedError(111, "Connection refused"),
}


def fake_fetch(host: str, port: int, timeout: float) -> datetime:
    answer = EXPIRES[host]
    if isinstance(answer, Exception):
        raise answer
    return answer


def test_parse_target_reads_host_and_optional_port() -> None:
    assert automation.parse_target("www.example.com") == ("www.example.com", 443)
    assert automation.parse_target("mail.example.com:8443") == ("mail.example.com", 8443)
    with pytest.raises(ValueError):
        automation.parse_target("https://www.example.com")
    with pytest.raises(ValueError):
        automation.parse_target("www.example.com:99999")


def test_expiry_from_cert_reads_not_after() -> None:
    cert = {"notAfter": "Jun  1 12:00:00 2027 GMT"}
    assert automation.expiry_from_cert(cert) == datetime(2027, 6, 1, 12, 0, tzinfo=UTC)


@pytest.mark.parametrize(
    ("host", "status", "days"),
    [
        ("www.example.com", "OK", 158),
        ("api.example.com", "WARN", 16),
        ("old.example.com", "CRIT", 5),
    ],
)
def test_check_classifies_by_days_left(host: str, status: str, days: int) -> None:
    result = automation.check(
        host, 443, automation.Limits(warn=30, crit=7), NOW, fake_fetch, timeout=5
    )
    assert (result.status, result.days_left) == (status, days)


def test_check_reports_connection_and_verification_errors() -> None:
    limits = automation.Limits(warn=30, crit=7)
    expired = automation.check("expired.example.com", 443, limits, NOW, fake_fetch, timeout=5)
    down = automation.check("down.example.com", 443, limits, NOW, fake_fetch, timeout=5)
    assert (expired.status, expired.detail) == (
        "ERROR",
        "certificate verify failed: certificate has expired",
    )
    assert (down.status, down.detail) == ("ERROR", "Connection refused")


def test_fetch_expiry_turns_a_timeout_into_an_error(monkeypatch: pytest.MonkeyPatch) -> None:
    def slow(address: tuple[str, int], timeout: float) -> socket.socket:
        raise TimeoutError("timed out")

    monkeypatch.setattr(automation.socket, "create_connection", slow)
    result = automation.check(
        "slow.example.com", 443, automation.Limits(), NOW, automation.fetch_expiry, 1
    )
    assert (result.status, result.detail) == ("ERROR", "timed out")


def test_main_prints_a_table_in_input_order_and_returns_1_on_problems(
    capsys: pytest.CaptureFixture[str],
) -> None:
    hosts = ["www.example.com", "api.example.com", "down.example.com"]
    assert automation.main(hosts, fetch=fake_fetch, now=NOW) == 1
    assert capsys.readouterr().out.splitlines() == [
        "STATUS  DAYS  EXPIRES     HOST",
        "OK       158  2027-06-01  www.example.com:443",
        "WARN      16  2027-01-10  api.example.com:443",
        "ERROR      -  -           down.example.com:443  (Connection refused)",
    ]


def test_main_returns_0_when_every_certificate_is_fine(
    capsys: pytest.CaptureFixture[str], tmp_path: Path
) -> None:
    targets = tmp_path / "hosts.txt"
    targets.write_text("# public sites\nwww.example.com\n\napi.example.com\n", encoding="utf-8")
    assert (
        automation.main(
            ["--file", str(targets), "--warn", "10", "--crit", "3"], fetch=fake_fetch, now=NOW
        )
        == 0
    )


@pytest.mark.parametrize(
    "args",
    [
        [],
        ["--warn", "5", "--crit", "10", "www.example.com"],
        ["bad host"],
        ["--file", "missing.txt"],
    ],
)
def test_wrong_arguments_exit_with_2(args: list[str]) -> None:
    with pytest.raises(SystemExit) as exit_info:
        automation.main(args, fetch=fake_fetch, now=NOW)
    assert exit_info.value.code == 2
