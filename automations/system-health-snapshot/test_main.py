import importlib.util
import json
import sys
from collections import namedtuple
from datetime import UTC, datetime
from pathlib import Path
from types import SimpleNamespace

import pytest

# Every automation has a main.py, so load this one by path under a unique name.
PATH = Path(__file__).with_name("main.py")
SPEC = importlib.util.spec_from_file_location(f"{PATH.parent.name}.main", PATH)
assert SPEC and SPEC.loader
automation = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = automation
SPEC.loader.exec_module(automation)

GB = 1024**3
Memory = namedtuple("Memory", "total available used percent")
Partition = namedtuple("Partition", "device mountpoint fstype opts")
Usage = namedtuple("Usage", "total used free percent")


def fake_psutil(
    cpu: float = 12.5, memory_percent: float = 40.0, root_percent: float = 50.0
) -> SimpleNamespace:
    """The parts of psutil the script calls, with fixed test-only values."""
    usages = {
        "/": Usage(100 * GB, int(root_percent) * GB, (100 - int(root_percent)) * GB, root_percent),
        "/data": Usage(500 * GB, 100 * GB, 400 * GB, 20.0),
    }

    def disk_usage(path: str) -> Usage:
        if path == "/mnt/cdrom":
            raise PermissionError("device not ready")
        return usages[path]

    return SimpleNamespace(
        cpu_percent=lambda interval: cpu,
        cpu_count=lambda logical=True: 8 if logical else 4,
        getloadavg=lambda: (0.5, 0.75, 1.0),
        virtual_memory=lambda: Memory(16 * GB, 9.6 * GB, 6.4 * GB, memory_percent),
        disk_partitions=lambda all=False: [
            Partition("/dev/sda1", "/", "ext4", "rw"),
            Partition("/dev/sdb1", "/data", "xfs", "rw"),
            Partition("/dev/sr0", "/mnt/cdrom", "iso9660", "ro"),
        ],
        disk_usage=disk_usage,
    )


NOW = datetime(2026, 12, 24, 10, 30, tzinfo=UTC)


def take(ps: SimpleNamespace, **limits: float) -> "automation.Snapshot":
    return automation.take_snapshot(
        ps, automation.Limits(**limits), now=NOW, hostname="web01.example.com"
    )


def test_snapshot_has_cpu_memory_and_every_readable_disk() -> None:
    snapshot = take(fake_psutil())
    assert snapshot.host == "web01.example.com"
    assert snapshot.taken_at == "2026-12-24T10:30:00+00:00"
    assert snapshot.cpu == automation.Cpu(
        percent=12.5, logical_cores=8, load_average=(0.5, 0.75, 1.0)
    )
    assert snapshot.memory == automation.Memory(total_gb=16.0, used_gb=6.4, percent=40.0)
    assert [disk.mount for disk in snapshot.disks] == ["/", "/data"]
    assert snapshot.disks[1] == automation.Disk(
        mount="/data", total_gb=500.0, used_gb=100.0, percent=20.0
    )
    assert snapshot.warnings == []


def test_warns_for_each_value_over_its_limit() -> None:
    snapshot = take(fake_psutil(cpu=97.0, memory_percent=91.5, root_percent=88.0), disk=85)
    assert snapshot.warnings == [
        "cpu at 97.0% (limit 90%)",
        "memory at 91.5% (limit 90%)",
        "disk / at 88.0% (limit 85%)",
    ]


def test_works_without_load_average() -> None:
    ps = fake_psutil()
    del ps.getloadavg  # Old psutil versions on Windows have no getloadavg.
    assert take(ps).cpu.load_average is None


def test_to_json_is_valid_and_stable(capsys: pytest.CaptureFixture[str]) -> None:
    data = json.loads(automation.to_json(take(fake_psutil())))
    assert list(data) == ["host", "taken_at", "cpu", "memory", "disks", "warnings"]
    assert data["disks"][0] == {"mount": "/", "total_gb": 100.0, "used_gb": 50.0, "percent": 50.0}


def test_main_prints_json_and_returns_0(
    capsys: pytest.CaptureFixture[str], monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(automation, "psutil", fake_psutil())
    assert automation.main([]) == 0
    assert json.loads(capsys.readouterr().out)["memory"]["percent"] == 40.0


def test_main_writes_the_file_and_fails_on_warnings_when_asked(
    capsys: pytest.CaptureFixture[str], monkeypatch: pytest.MonkeyPatch, tmp_path: Path
) -> None:
    monkeypatch.setattr(automation, "psutil", fake_psutil(cpu=99.0))
    output = tmp_path / "snapshots" / "web01.json"
    assert automation.main(["--output", str(output), "--fail-on-warning"]) == 1
    assert json.loads(output.read_text(encoding="utf-8"))["warnings"] == [
        "cpu at 99.0% (limit 90%)"
    ]
    captured = capsys.readouterr()
    assert captured.out == ""
    assert "WARNING: cpu at 99.0% (limit 90%)" in captured.err


def test_warnings_alone_do_not_fail_the_run(
    capsys: pytest.CaptureFixture[str], monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(automation, "psutil", fake_psutil(cpu=99.0))
    assert automation.main([]) == 0


@pytest.mark.parametrize(
    "args", [["--cpu-limit", "0"], ["--disk-limit", "101"], ["--interval", "-1"]]
)
def test_wrong_arguments_exit_with_2(args: list[str]) -> None:
    with pytest.raises(SystemExit) as exit_info:
        automation.main(args)
    assert exit_info.value.code == 2
