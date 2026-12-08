"""The machine a run executes on: what it has (CPU, RAM, disk), and what a run uses of it.

Standard library only, so it runs before anything else is installed. Linux reads /proc and the cgroup
limits (GitHub Actions runners, Hugging Face Jobs containers); macOS reads sysctl, without sampling.

    python -m data_lab_dagster.machine available                 # what the machine has, as JSON
    python -m data_lab_dagster.machine sample usage.csv          # one row per second until stopped (SIGTERM)
    python -m data_lab_dagster.machine summary usage.csv         # peak and mean of the samples, as JSON
    python -m data_lab_dagster.machine markdown before.json usage.csv   # both, as a table for $GITHUB_STEP_SUMMARY

The Dagster benchmark pipeline (platforms.py) stores available() with each run's record.
"""

import csv
import json
import os
import platform
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

GB = 1024**3


def _read(path: str) -> str | None:
    try:
        return Path(path).read_text().strip()
    except OSError:
        return None


def _meminfo() -> dict[str, int]:
    """/proc/meminfo in bytes, e.g. {"MemTotal": ..., "MemAvailable": ...}; empty off Linux."""
    out = {}
    for line in (_read("/proc/meminfo") or "").splitlines():
        key, _, value = line.partition(":")
        parts = value.split()
        if parts:
            out[key] = int(parts[0]) * (1024 if parts[-1] == "kB" else 1)
    return out


def _sysctl(name: str) -> str | None:
    try:
        return subprocess.run(["sysctl", "-n", name], capture_output=True, text=True, check=True).stdout.strip()  # noqa: S603, S607
    except (OSError, subprocess.CalledProcessError):
        return None


def _cpu_model() -> str | None:
    for line in (_read("/proc/cpuinfo") or "").splitlines():
        if line.startswith("model name"):
            return line.split(":", 1)[1].strip()
    return _sysctl("machdep.cpu.brand_string") or platform.processor() or None


def _cgroup_limits() -> dict[str, float | None]:
    """A container's own limits (cgroup v2), which can be lower than the host's: CPUs and memory."""
    cpus = memory = None
    if (cpu_max := _read("/sys/fs/cgroup/cpu.max")) and not cpu_max.startswith("max"):
        quota, period = cpu_max.split()
        cpus = int(quota) / int(period)
    if (mem_max := _read("/sys/fs/cgroup/memory.max")) and mem_max != "max":
        memory = int(mem_max) / GB
    return {"cpus": cpus, "memory_gb": memory}


def compute_location() -> str:
    """Where this runs: PLATFORMS_COMPUTE if set (the workflows set it), else a guess."""
    if where := os.environ.get("PLATFORMS_COMPUTE"):
        return where
    if os.environ.get("GITHUB_ACTIONS"):
        return "github-actions"
    return "laptop"


def available(path: str = ".") -> dict:
    """What the machine has, now: CPUs, memory total and free, disk total and free where `path` is."""
    mem = _meminfo()
    total = mem.get("MemTotal") or int(_sysctl("hw.memsize") or 0) or None
    disk = shutil.disk_usage(path)
    affinity = len(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None
    return {
        "compute": compute_location(),
        "label": os.environ.get("PLATFORMS_RUN_LABEL"),  # the workflow's run id and repeat, to join its usage file
        "runner": os.environ.get("RUNNER_NAME"),
        "image": os.environ.get("ImageOS"),
        "os": f"{platform.system()} {platform.release()}",
        "arch": platform.machine(),
        "cpu_model": _cpu_model(),
        "cpus": os.cpu_count(),
        "cpus_usable": affinity,
        "memory_total_gb": round(total / GB, 2) if total else None,
        "memory_available_gb": round(mem["MemAvailable"] / GB, 2) if "MemAvailable" in mem else None,
        "swap_total_gb": round(mem["SwapTotal"] / GB, 2) if "SwapTotal" in mem else None,
        "disk_path": str(Path(path).resolve()),
        "disk_total_gb": round(disk.total / GB, 2),
        "disk_free_gb": round(disk.free / GB, 2),
        "cgroup": _cgroup_limits(),
    }


def _cpu_times() -> tuple[int, int]:
    """(busy, total) jiffies of all CPUs, from /proc/stat."""
    fields = [int(x) for x in (_read("/proc/stat") or "cpu 0").splitlines()[0].split()[1:]]
    idle = sum(fields[3:5])  # idle + iowait
    return sum(fields) - idle, sum(fields)


def sample(out: str, interval: float = 1.0, path: str = ".") -> None:
    """Append one row per interval to `out` until SIGTERM/SIGINT: CPU %, memory used, disk used."""
    if not Path("/proc/stat").exists():
        print("machine sample: Linux only (/proc), nothing sampled", file=sys.stderr)
        return
    stop = False

    def _stop(*_):
        nonlocal stop
        stop = True

    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)
    with open(out, "w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["time", "cpu_pct", "mem_used_gb", "mem_available_gb", "disk_used_gb"])
        busy0, total0 = _cpu_times()
        while not stop:
            time.sleep(interval)
            busy, total = _cpu_times()
            cpu = 100 * (busy - busy0) / (total - total0) if total > total0 else 0.0
            busy0, total0 = busy, total
            mem = _meminfo()
            used = mem["MemTotal"] - mem["MemAvailable"]
            disk = shutil.disk_usage(path)
            writer.writerow(
                [
                    round(time.time(), 1),
                    round(cpu, 1),
                    round(used / GB, 3),
                    round(mem["MemAvailable"] / GB, 3),
                    round(disk.used / GB, 3),
                ]
            )
            f.flush()


def summary(samples: str) -> dict:
    """Peak and mean of a sample file: what the run used of what the machine had."""
    with open(samples) as f:
        rows = [{k: float(v) for k, v in row.items()} for row in csv.DictReader(f)]
    if not rows:
        return {"samples": 0}

    def col(name):
        return [r[name] for r in rows]

    return {
        "samples": len(rows),
        "seconds": round(rows[-1]["time"] - rows[0]["time"], 1),
        "cpu_pct_mean": round(sum(col("cpu_pct")) / len(rows), 1),
        "cpu_pct_peak": max(col("cpu_pct")),
        "mem_used_gb_start": rows[0]["mem_used_gb"],
        "mem_used_gb_peak": max(col("mem_used_gb")),
        "mem_available_gb_min": min(col("mem_available_gb")),
        "disk_used_gb_start": rows[0]["disk_used_gb"],
        "disk_used_gb_peak": max(col("disk_used_gb")),
    }


def markdown(before: dict, used: dict) -> str:
    """The machine and its use as a Markdown table, for a GitHub Actions job summary."""
    cg = before.get("cgroup") or {}
    lines = [
        "| | Available | Used during the run |",
        "|---|---|---|",
        f"| CPU | {before['cpus']} × {before['cpu_model']}"
        + (f" (container limit {cg['cpus']})" if cg.get("cpus") else "")
        + f" | mean {used.get('cpu_pct_mean')} %, peak {used.get('cpu_pct_peak')} % |",
        f"| RAM | {before['memory_total_gb']} GB, {before['memory_available_gb']} GB free"
        + (f" (container limit {cg['memory_gb']:.1f} GB)" if cg.get("memory_gb") else "")
        + f" | peak {used.get('mem_used_gb_peak')} GB used (from {used.get('mem_used_gb_start')} GB),"
        f" lowest free {used.get('mem_available_gb_min')} GB |",
        f"| Disk | {before['disk_total_gb']} GB, {before['disk_free_gb']} GB free ({before['disk_path']})"
        f" | peak {used.get('disk_used_gb_peak')} GB used (from {used.get('disk_used_gb_start')} GB) |",
        "",
        f"{before['compute']}, {before['os']} {before['arch']}"
        + (f", runner {before['runner']}" if before.get("runner") else "")
        + (f", image {before['image']}" if before.get("image") else "")
        + f"; {used.get('samples', 0)} samples over {used.get('seconds', 0)} s.",
    ]
    return "\n".join(lines)


def main() -> None:
    command, *args = sys.argv[1:] or ["available"]
    if command == "available":
        print(json.dumps(available(*args), indent=2))
    elif command == "sample":
        sample(args[0], *(float(a) for a in args[1:2]))
    elif command == "summary":
        print(json.dumps(summary(args[0]), indent=2))
    elif command == "markdown":
        print(markdown(json.loads(Path(args[0]).read_text()), summary(args[1])))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
