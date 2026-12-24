"""Capture CPU, memory and disk usage of this machine into a JSON snapshot."""

import argparse
import json
import socket
import sys
from dataclasses import asdict, dataclass, field
from datetime import UTC, datetime
from pathlib import Path
from typing import Any

import psutil

GB = 1024**3


@dataclass(frozen=True)
class Cpu:
    percent: float
    logical_cores: int
    load_average: tuple[float, float, float] | None  # 1, 5 and 15 minutes; None if unsupported.


@dataclass(frozen=True)
class Memory:
    total_gb: float
    used_gb: float
    percent: float


@dataclass(frozen=True)
class Disk:
    mount: str
    total_gb: float
    used_gb: float
    percent: float


@dataclass(frozen=True)
class Limits:
    cpu: float = 90
    memory: float = 90
    disk: float = 85


@dataclass(frozen=True)
class Snapshot:
    host: str
    taken_at: str
    cpu: Cpu
    memory: Memory
    disks: list[Disk]
    warnings: list[str] = field(default_factory=list)


def gigabytes(size: float) -> float:
    return round(size / GB, 1)


def read_disks(ps: Any) -> list[Disk]:
    disks: list[Disk] = []
    for partition in ps.disk_partitions(all=False):
        try:
            usage = ps.disk_usage(partition.mountpoint)
        except OSError:
            continue  # An empty card reader or CD drive: nothing to measure.
        disks.append(
            Disk(partition.mountpoint, gigabytes(usage.total), gigabytes(usage.used), usage.percent)
        )
    return disks


def find_warnings(cpu: Cpu, memory: Memory, disks: list[Disk], limits: Limits) -> list[str]:
    warnings = []
    if cpu.percent > limits.cpu:
        warnings.append(f"cpu at {cpu.percent}% (limit {limits.cpu:g}%)")
    if memory.percent > limits.memory:
        warnings.append(f"memory at {memory.percent}% (limit {limits.memory:g}%)")
    warnings += [
        f"disk {disk.mount} at {disk.percent}% (limit {limits.disk:g}%)"
        for disk in disks
        if disk.percent > limits.disk
    ]
    return warnings


def take_snapshot(
    ps: Any, limits: Limits, now: datetime, hostname: str, interval: float = 1.0
) -> Snapshot:
    """Read the machine through `ps` (the psutil module, or a fake in tests)."""
    load = ps.getloadavg() if hasattr(ps, "getloadavg") else None
    # cpu_percent needs an interval: it compares two readings taken that far apart.
    cpu = Cpu(ps.cpu_percent(interval=interval), ps.cpu_count(logical=True), load)
    vm = ps.virtual_memory()
    memory = Memory(gigabytes(vm.total), gigabytes(vm.used), vm.percent)
    disks = read_disks(ps)
    warnings = find_warnings(cpu, memory, disks, limits)
    return Snapshot(hostname, now.isoformat(), cpu, memory, disks, warnings)


def to_json(snapshot: Snapshot) -> str:
    return json.dumps(asdict(snapshot), indent=2)


def percent(text: str) -> float:
    value = float(text)
    if not 0 < value <= 100:
        raise argparse.ArgumentTypeError("must be more than 0 and at most 100")
    return value


def seconds(text: str) -> float:
    value = float(text)
    if value < 0:
        raise argparse.ArgumentTypeError("cannot be negative")
    return value


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, help="write the JSON here instead of stdout")
    parser.add_argument("--cpu-limit", type=percent, default=90, help="warn above (default: 90)")
    parser.add_argument("--memory-limit", type=percent, default=90, help="warn above (default: 90)")
    parser.add_argument("--disk-limit", type=percent, default=85, help="warn above (default: 85)")
    parser.add_argument("--interval", type=seconds, default=1.0, help="CPU sample, s (default: 1)")
    parser.add_argument("--fail-on-warning", action="store_true", help="exit 1 if any warning")
    args = parser.parse_args(argv)

    limits = Limits(args.cpu_limit, args.memory_limit, args.disk_limit)
    now = datetime.now(UTC).replace(microsecond=0)
    snapshot = take_snapshot(psutil, limits, now, socket.gethostname(), args.interval)

    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(to_json(snapshot) + "\n", encoding="utf-8")
        print(f"snapshot written to {args.output}", file=sys.stderr)
    else:
        print(to_json(snapshot))
    for warning in snapshot.warnings:
        print(f"WARNING: {warning}", file=sys.stderr)
    return 1 if args.fail_on_warning and snapshot.warnings else 0


if __name__ == "__main__":
    sys.exit(main())
