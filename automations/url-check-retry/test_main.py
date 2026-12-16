import importlib.util
import ssl
import sys
import threading
from collections.abc import Iterator
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from typing import Any
from urllib.error import URLError

import pytest

# Every automation has a main.py, so load this one by path under a unique name.
PATH = Path(__file__).with_name("main.py")
SPEC = importlib.util.spec_from_file_location(f"{PATH.parent.name}.main", PATH)
assert SPEC and SPEC.loader
automation = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = automation
SPEC.loader.exec_module(automation)


URL = "https://api.example.com/health"


class FakeNetwork:
    """Replays one outcome per attempt and records the waits, so tests never really sleep."""

    def __init__(self) -> None:
        self.outcomes: list[int | Exception] = []
        self.calls: list[str] = []
        self.waits: list[float] = []

    def fetch_status(self, url: str, timeout: float) -> int:
        self.calls.append(url)
        outcome = self.outcomes.pop(0)
        if isinstance(outcome, Exception):
            raise outcome
        return outcome


@pytest.fixture
def network(monkeypatch: pytest.MonkeyPatch) -> FakeNetwork:
    fake = FakeNetwork()
    monkeypatch.setattr(automation, "fetch_status", fake.fetch_status)
    monkeypatch.setattr(automation.time, "sleep", fake.waits.append)
    return fake


@pytest.fixture
def server() -> Iterator[str]:
    """A local server that answers /<code> with that status code."""

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            self.send_response(int(self.path.strip("/")))
            self.end_headers()

        def log_message(self, format: str, *args: object) -> None:
            pass

    with HTTPServer(("127.0.0.1", 0), Handler) as httpd:
        thread = threading.Thread(target=httpd.serve_forever)
        thread.start()
        yield f"http://127.0.0.1:{httpd.server_port}"
        httpd.shutdown()
        thread.join()


def check(retries: int = 2) -> Any:
    return automation.check_url(URL, retries=retries, backoff=1.0, timeout=5.0)


@pytest.mark.parametrize("code", [200, 404, 503])
def test_fetch_status_returns_error_codes_too(server: str, code: int) -> None:
    assert automation.fetch_status(f"{server}/{code}", timeout=5.0) == code


def test_first_success_does_not_retry(network: FakeNetwork) -> None:
    network.outcomes = [200]
    assert check() == automation.Result(URL, up=True, attempts=1, detail="HTTP 200")
    assert network.waits == []


@pytest.mark.parametrize(
    "failure", [503, 429, ConnectionRefusedError("refused"), TimeoutError("timed out")]
)
def test_temporary_failure_recovers(network: FakeNetwork, failure: int | Exception) -> None:
    network.outcomes = [failure, 200]
    assert check() == automation.Result(URL, up=True, attempts=2, detail="HTTP 200")


def test_wait_doubles_and_stops_after_the_last_attempt(network: FakeNetwork) -> None:
    network.outcomes = [503, 503, 503, 503]
    assert check(retries=3) == automation.Result(URL, up=False, attempts=4, detail="HTTP 503")
    assert network.waits == [1.0, 2.0, 4.0]


def test_permanent_failure_is_not_retried(network: FakeNetwork) -> None:
    network.outcomes = [404]
    assert check() == automation.Result(URL, up=False, attempts=1, detail="HTTP 404")


def test_network_error_is_reported(network: FakeNetwork) -> None:
    network.outcomes = [TimeoutError("timed out")]
    assert check(retries=0) == automation.Result(URL, up=False, attempts=1, detail="timed out")


def test_invalid_certificate_is_not_retried(network: FakeNetwork) -> None:
    network.outcomes = [URLError(ssl.SSLCertVerificationError("certificate has expired"))]
    result = check()
    assert (result.up, result.attempts) == (False, 1)
    assert "certificate has expired" in result.detail


def test_urllib_wrapper_is_removed_from_the_message(network: FakeNetwork) -> None:
    network.outcomes = [URLError("name not found")]
    assert check(retries=0).detail == "name not found"


def test_main_checks_every_url_and_returns_1_if_one_is_down(
    network: FakeNetwork, capsys: pytest.CaptureFixture[str]
) -> None:
    network.outcomes = [404, 200]
    assert automation.main(["https://a.example.com", "https://b.example.com"]) == 1
    assert capsys.readouterr().out == (
        "DOWN  1 attempt(s)  https://a.example.com  HTTP 404\n"
        "UP    1 attempt(s)  https://b.example.com  HTTP 200\n"
    )


def test_main_reads_urls_from_file(network: FakeNetwork, tmp_path: Path) -> None:
    path = tmp_path / "urls.txt"
    path.write_text(f"# production\n\n  {URL}  \n", encoding="utf-8")
    network.outcomes = [200]
    assert automation.main(["--file", str(path)]) == 0
    assert network.calls == [URL]


@pytest.mark.parametrize(
    "argv",
    [
        [],
        ["api.example.com"],
        ["file:///etc/hosts"],
        ["https://"],
        ["https://api.example.com:port"],
        ["https://api.example.com/a b"],
        ["--file", "missing-urls.txt"],
        [URL, "--retries", "-1"],
        [URL, "--backoff", "-1"],
        [URL, "--timeout", "0"],
    ],
)
def test_invalid_input_exits_2_without_any_request(network: FakeNetwork, argv: list[str]) -> None:
    with pytest.raises(SystemExit) as error:
        automation.main(argv)
    assert error.value.code == 2
    assert network.calls == []
