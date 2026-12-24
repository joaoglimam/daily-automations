import importlib.util
import sys
from datetime import date
from pathlib import Path
from typing import Any

import pytest
import requests

# Every automation has a main.py, so load this one by path under a unique name.
PATH = Path(__file__).with_name("main.py")
SPEC = importlib.util.spec_from_file_location(f"{PATH.parent.name}.main", PATH)
assert SPEC and SPEC.loader
automation = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = automation
SPEC.loader.exec_module(automation)

# The shape of the Nager.Date API answer, trimmed to the fields the script reads.
HOLIDAYS = [
    {
        "date": "2026-12-25",
        "name": "Christmas Day",
        "global": True,
        "counties": None,
        "types": ["Public"],
    },
    {
        "date": "2026-07-09",
        "name": "Constitutionalist Revolution",
        "global": False,
        "counties": ["BR-SP"],
        "types": ["Public"],
    },
    {
        "date": "2026-02-16",
        "name": "Carnival",
        "global": True,
        "counties": None,
        "types": ["Bank", "Optional"],
    },
]


class FakeResponse:
    def __init__(self, status: int, body: Any) -> None:
        self.status_code = status
        self.body = body

    def raise_for_status(self) -> None:
        if self.status_code >= 400:
            raise requests.HTTPError(f"{self.status_code} error")

    def json(self) -> Any:
        if isinstance(self.body, Exception):
            raise self.body
        return self.body


class FakeSession:
    """Stands in for requests.Session: records each call and answers or raises."""

    def __init__(self, answer: FakeResponse | Exception) -> None:
        self.answer = answer
        self.calls: list[tuple[str, float]] = []

    def get(self, url: str, timeout: float) -> FakeResponse:
        self.calls.append((url, timeout))
        if isinstance(self.answer, Exception):
            raise self.answer
        return self.answer


def run(capsys: pytest.CaptureFixture[str], session: FakeSession, *args: str) -> tuple[int, str]:
    code = automation.main(list(args), session=session)
    out, err = capsys.readouterr()
    return code, out + err


def test_fetch_holidays_calls_the_year_and_country_url() -> None:
    session = FakeSession(FakeResponse(200, HOLIDAYS))
    holidays = automation.fetch_holidays(2026, "BR", session, timeout=4)
    assert session.calls == [("https://date.nager.at/api/v3/PublicHolidays/2026/BR", 4)]
    assert holidays[0].day == date(2026, 12, 25)
    assert holidays[1].regions == ("BR-SP",)


def test_find_holiday_counts_national_public_holidays_only() -> None:
    holidays = [automation.Holiday.from_api(item) for item in HOLIDAYS]
    assert automation.find_holiday(holidays, date(2026, 12, 25), None).name == "Christmas Day"
    assert (
        automation.find_holiday(holidays, date(2026, 2, 16), None) is None
    )  # optional, not public
    assert automation.find_holiday(holidays, date(2026, 7, 9), None) is None  # regional


def test_find_holiday_includes_the_given_region() -> None:
    holidays = [automation.Holiday.from_api(item) for item in HOLIDAYS]
    assert (
        automation.find_holiday(holidays, date(2026, 7, 9), "BR-SP").name
        == "Constitutionalist Revolution"
    )
    assert automation.find_holiday(holidays, date(2026, 7, 9), "BR-RJ") is None


def test_blocks_the_deploy_on_a_holiday(capsys: pytest.CaptureFixture[str]) -> None:
    session = FakeSession(FakeResponse(200, HOLIDAYS))
    code, output = run(capsys, session, "--country", "br", "--date", "2026-12-25")
    assert code == 1
    assert output == "BLOCKED: 2026-12-25 is Christmas Day (BR). Deploy on the next working day.\n"


def test_allows_the_deploy_on_a_working_day(capsys: pytest.CaptureFixture[str]) -> None:
    session = FakeSession(FakeResponse(200, HOLIDAYS))
    code, output = run(capsys, session, "--country", "BR", "--date", "2026-12-28")
    assert code == 0
    assert output == "OK: 2026-12-28 is not a public holiday in BR.\n"


def test_uses_today_when_no_date_is_given(
    capsys: pytest.CaptureFixture[str], monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(automation, "today", lambda: date(2026, 12, 25))
    code, _ = run(capsys, FakeSession(FakeResponse(200, HOLIDAYS)), "--country", "BR")
    assert code == 1


@pytest.mark.parametrize(
    "answer",
    [
        requests.ConnectionError("no route to host"),
        requests.Timeout("read timed out"),
        FakeResponse(500, []),
        FakeResponse(200, ValueError("not JSON")),
        FakeResponse(200, {"unexpected": "object"}),
    ],
)
def test_blocks_with_exit_3_when_the_api_fails(
    capsys: pytest.CaptureFixture[str], answer: FakeResponse | Exception
) -> None:
    code, output = run(capsys, FakeSession(answer), "--country", "BR", "--date", "2026-12-28")
    assert code == 3
    assert output.startswith("ERROR: could not check the holidays")


def test_allow_on_error_lets_the_deploy_go_when_the_api_fails(
    capsys: pytest.CaptureFixture[str],
) -> None:
    session = FakeSession(requests.ConnectionError("no route to host"))
    code, output = run(capsys, session, "--country", "BR", "--allow-on-error")
    assert code == 0
    assert "WARNING" in output


def test_a_country_without_data_is_an_error(capsys: pytest.CaptureFixture[str]) -> None:
    # The API answers 404 for an unknown country code.
    code, _ = run(capsys, FakeSession(FakeResponse(404, None)), "--country", "XX")
    assert code == 3


@pytest.mark.parametrize(
    "args",
    [
        [],
        ["--country", "BRA"],
        ["--country", "BR", "--date", "25/12/2026"],
        ["--country", "BR", "--region", "SP"],
    ],
)
def test_wrong_arguments_exit_with_2(args: list[str]) -> None:
    with pytest.raises(SystemExit) as exit_info:
        automation.main(args, session=FakeSession(FakeResponse(200, HOLIDAYS)))
    assert exit_info.value.code == 2
