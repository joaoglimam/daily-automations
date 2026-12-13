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


def test_greet() -> None:
    assert automation.greet("example") == "Hello from example"


def test_main_prints_default_greeting(capsys: pytest.CaptureFixture[str]) -> None:
    assert automation.main([]) == 0
    assert capsys.readouterr().out == "Hello from __SLUG__\n"
