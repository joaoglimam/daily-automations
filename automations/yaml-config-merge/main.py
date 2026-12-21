"""Deep-merge a base YAML config with one or more environment overrides and print the result."""

import argparse
import sys
from functools import reduce
from pathlib import Path
from typing import Any

import yaml


def deep_merge(base: dict[str, Any], override: dict[str, Any]) -> dict[str, Any]:
    """Return a new dict: base updated by override, without changing either one.

    - Two dicts under the same key are merged the same way (recursion).
    - Anything else (lists, strings, numbers) is replaced by the override.
    - A key set to null (~) in the override is removed from the result.
    """
    merged: dict[str, Any] = {}
    for key, value in base.items():
        # Copy nested dicts too, so changing the result never changes the input.
        merged[key] = deep_merge(value, {}) if isinstance(value, dict) else _copy(value)

    for key, value in override.items():
        if value is None:
            merged.pop(key, None)
        elif isinstance(value, dict) and isinstance(merged.get(key), dict):
            merged[key] = deep_merge(merged[key], value)
        else:
            merged[key] = deep_merge(value, {}) if isinstance(value, dict) else _copy(value)
    return merged


def _copy(value: Any) -> Any:
    """Copy lists so the result does not share them with the input."""
    if isinstance(value, list):
        return [deep_merge(item, {}) if isinstance(item, dict) else _copy(item) for item in value]
    return value


def load_yaml(path: Path) -> dict[str, Any]:
    """Read a YAML file whose top level is a mapping. An empty file is an empty mapping."""
    data = yaml.safe_load(path.read_text(encoding="utf-8"))
    if data is None:
        return {}
    if not isinstance(data, dict):
        raise TypeError(f"{path}: the top level must be a mapping (key: value)")
    return data


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path, help="base config file")
    parser.add_argument(
        "overrides", type=Path, nargs="+", metavar="override", help="applied left to right"
    )
    parser.add_argument("--output", type=Path, help="write to this file instead of printing")
    args = parser.parse_args(argv)

    try:
        configs = [load_yaml(path) for path in [args.base, *args.overrides]]
    except OSError as error:
        parser.error(f"cannot read {error.filename}: {error.strerror}")
    except yaml.YAMLError as error:
        parser.error(f"invalid YAML: {error}")
    except TypeError as error:
        parser.error(str(error))

    merged = reduce(deep_merge, configs)
    # sort_keys=False keeps the order of the base file, which people recognise.
    text = yaml.safe_dump(merged, sort_keys=False, allow_unicode=True)

    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(text, encoding="utf-8")
    else:
        print(text, end="")
    return 0


if __name__ == "__main__":
    sys.exit(main())
