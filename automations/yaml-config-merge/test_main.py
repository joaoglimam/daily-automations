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


BASE = """\
app:
  name: shop-api
  port: 8080
  features: [login, search]
database:
  host: db.dev.example.com
  pool:
    min: 2
    max: 10
log_level: debug
"""

PROD = """\
database:
  host: db.prod.example.com
  pool:
    max: 50
app:
  features: [login]
log_level: ~
"""


def write(tmp_path: Path, name: str, text: str) -> Path:
    path = tmp_path / name
    path.write_text(text, encoding="utf-8")
    return path


def test_deep_merge_merges_nested_dicts() -> None:
    merged = automation.deep_merge({"db": {"host": "a", "port": 5432}}, {"db": {"host": "b"}})
    assert merged == {"db": {"host": "b", "port": 5432}}


def test_deep_merge_replaces_lists_and_scalars() -> None:
    merged = automation.deep_merge({"tags": [1, 2], "x": 1}, {"tags": [3], "x": "one"})
    assert merged == {"tags": [3], "x": "one"}


def test_deep_merge_replaces_a_dict_with_a_scalar() -> None:
    assert automation.deep_merge({"db": {"host": "a"}}, {"db": "sqlite"}) == {"db": "sqlite"}


def test_deep_merge_removes_keys_set_to_null() -> None:
    merged = automation.deep_merge({"a": 1, "b": {"c": 2, "d": 3}}, {"a": None, "b": {"d": None}})
    assert merged == {"b": {"c": 2}}


def test_deep_merge_keeps_new_keys_and_base_order() -> None:
    merged = automation.deep_merge({"a": 1, "b": 2}, {"c": 3, "a": 10})
    assert list(merged) == ["a", "b", "c"]


def test_deep_merge_does_not_change_its_inputs() -> None:
    base = {"db": {"host": "a", "tags": ["x"]}}
    override = {"db": {"host": "b"}}
    merged = automation.deep_merge(base, override)
    merged["db"]["tags"].append("y")
    assert base == {"db": {"host": "a", "tags": ["x"]}}
    assert override == {"db": {"host": "b"}}


def test_load_yaml_treats_an_empty_file_as_empty(tmp_path: Path) -> None:
    assert automation.load_yaml(write(tmp_path, "empty.yml", "")) == {}


def test_load_yaml_rejects_a_list_at_the_top(tmp_path: Path) -> None:
    with pytest.raises(TypeError, match="mapping"):
        automation.load_yaml(write(tmp_path, "list.yml", "- a\n- b\n"))


def test_main_prints_the_merged_config(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    base = write(tmp_path, "base.yml", BASE)
    prod = write(tmp_path, "prod.yml", PROD)
    assert automation.main([str(base), str(prod)]) == 0
    assert capsys.readouterr().out == (
        "app:\n"
        "  name: shop-api\n"
        "  port: 8080\n"
        "  features:\n"
        "  - login\n"
        "database:\n"
        "  host: db.prod.example.com\n"
        "  pool:\n"
        "    min: 2\n"
        "    max: 50\n"
    )


def test_main_applies_overrides_in_order(
    tmp_path: Path, capsys: pytest.CaptureFixture[str]
) -> None:
    base = write(tmp_path, "base.yml", "port: 1\nhost: a\n")
    first = write(tmp_path, "first.yml", "port: 2\n")
    second = write(tmp_path, "second.yml", "port: 3\n")
    assert automation.main([str(base), str(first), str(second)]) == 0
    assert capsys.readouterr().out == "port: 3\nhost: a\n"


def test_main_writes_to_output_file(tmp_path: Path, capsys: pytest.CaptureFixture[str]) -> None:
    base = write(tmp_path, "base.yml", BASE)
    prod = write(tmp_path, "prod.yml", PROD)
    out = tmp_path / "out" / "merged.yml"
    assert automation.main([str(base), str(prod), "--output", str(out)]) == 0
    assert capsys.readouterr().out == ""
    assert "host: db.prod.example.com" in out.read_text(encoding="utf-8")


@pytest.mark.parametrize(
    ("name", "text", "message"),
    [
        ("missing.yml", None, "missing.yml"),
        ("broken.yml", "a: [1, 2\n", "invalid YAML"),
        ("list.yml", "- a\n", "mapping"),
    ],
)
def test_main_exits_2_on_a_bad_file(
    tmp_path: Path,
    capsys: pytest.CaptureFixture[str],
    name: str,
    text: str | None,
    message: str,
) -> None:
    base = write(tmp_path, "base.yml", BASE)
    bad = tmp_path / name if text is None else write(tmp_path, name, text)
    with pytest.raises(SystemExit) as exit_info:
        automation.main([str(base), str(bad)])
    assert exit_info.value.code == 2
    assert message in capsys.readouterr().err


def test_main_needs_at_least_one_override(tmp_path: Path) -> None:
    base = write(tmp_path, "base.yml", BASE)
    with pytest.raises(SystemExit) as exit_info:
        automation.main([str(base)])
    assert exit_info.value.code == 2
