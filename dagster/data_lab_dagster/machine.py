"""The machine a run executes on: what it has (CPU, RAM, disk), and what a run uses of it.

Standard library only, so it runs before anything else is installed. Linux reads /proc and the cgroup
limits; macOS reads sysctl, without sampling.

Two scopes. On a VM of its own (a GitHub Actions runner) the machine is what /proc reports. In a container
with limits (Hugging Face Jobs) /proc reports the shared host, other tenants included, so the container's
own accounting is used instead: CPU time and memory of its cgroup, as a share of its limits, and for disk
the bytes under the run's folders (the repo and TMPDIR), since the volume is the host's.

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
import tempfile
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


def in_container() -> bool:
    """True in a container with its own CPU or memory limit: its use is measured from its cgroup."""
    limits = _cgroup_limits()
    return bool(limits["cpus"] or limits["memory_gb"])


def _cgroup_cpu_usec() -> int:
    for line in (_read("/sys/fs/cgroup/cpu.stat") or "").splitlines():
        if line.startswith("usage_usec "):
            return int(line.split()[1])
    return 0


def _cgroup_memory() -> int:
    """The container's memory in use, in bytes (page cache included, as its limit counts it)."""
    return int(_read("/sys/fs/cgroup/memory.current") or 0)


def _bytes_under(paths: list[str]) -> int:
    """Size of the files under `paths` (not following links): what a run wrote, in a shared volume."""
    total = 0
    for root in paths:
        for folder, _, files in os.walk(root):
            for name in files:
                try:
                    total += os.lstat(os.path.join(folder, name)).st_size
                except OSError:
                    pass
    return total


def _run_folders(path: str) -> list[str]:
    tmp = tempfile.gettempdir()
    return [path] if Path(tmp).resolve().is_relative_to(Path(path).resolve()) else [path, tmp]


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
    limits = _cgroup_limits()
    container = in_container()
    return {
        # machine: the numbers below are this machine's; container: the host's, and `cgroup` is ours.
        "scope": "container" if container else "machine",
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
        "cgroup": {
            **limits,
            "memory_available_gb": round(limits["memory_gb"] - _cgroup_memory() / GB, 2)
            if limits["memory_gb"]
            else None,
        },
    }


def _cpu_times() -> tuple[int, int]:
    """(busy, total) jiffies of all CPUs, from /proc/stat."""
    fields = [int(x) for x in (_read("/proc/stat") or "cpu 0").splitlines()[0].split()[1:]]
    idle = sum(fields[3:5])  # idle + iowait
    return sum(fields) - idle, sum(fields)


def sample(out: str, interval: float = 1.0, path: str = ".") -> None:
    """Append one row per interval to `out` until SIGTERM/SIGINT: CPU %, memory and disk used.

    On a machine of its own: CPU % of all its CPUs, memory used and available, disk used on the volume.
    In a container: CPU % of its CPU limit, its memory and what is left under the limit, and the bytes
    under the run's folders (walked every 10 samples).
    """
    if not Path("/proc/stat").exists():
        print("machine sample: Linux only (/proc), nothing sampled", file=sys.stderr)
        return
    stop = False

    def _stop(*_):
        nonlocal stop
        stop = True

    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)
    container = in_container()
    limits = _cgroup_limits()
    cpu_limit = limits["cpus"] or len(os.sched_getaffinity(0))
    mem_limit = (limits["memory_gb"] or 0) * GB or _meminfo()["MemTotal"]
    folders = _run_folders(path)
    with open(out, "w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["time", "cpu_pct", "mem_used_gb", "mem_available_gb", "disk_used_gb", "scope"])
        busy0, total0 = _cpu_times()
        usec0, t0 = _cgroup_cpu_usec(), time.monotonic()
        disk_used, n = 0, 0
        while not stop:
            time.sleep(interval)
            if container:
                usec, t = _cgroup_cpu_usec(), time.monotonic()
                cpu = 100 * (usec - usec0) / ((t - t0) * 1e6 * cpu_limit) if t > t0 else 0.0
                usec0, t0 = usec, t
                used = _cgroup_memory()
                left = mem_limit - used
                if n % 10 == 0:
                    disk_used = _bytes_under(folders)
            else:
                busy, total = _cpu_times()
                cpu = 100 * (busy - busy0) / (total - total0) if total > total0 else 0.0
                busy0, total0 = busy, total
                mem = _meminfo()
                used, left = mem["MemTotal"] - mem["MemAvailable"], mem["MemAvailable"]
                disk_used = shutil.disk_usage(path).used
            n += 1
            writer.writerow(
                [
                    round(time.time(), 1),
                    round(cpu, 1),
                    round(used / GB, 3),
                    round(left / GB, 3),
                    round(disk_used / GB, 3),
                    "container" if container else "machine",
                ]
            )
            f.flush()


def summary(samples: str) -> dict:
    """Peak and mean of a sample file: what the run used of what the machine had."""
    with open(samples) as f:
        rows = [{k: v if k == "scope" else float(v) for k, v in row.items()} for row in csv.DictReader(f)]
    if not rows:
        return {"samples": 0}

    def col(name):
        return [r[name] for r in rows]

    return {
        "scope": rows[0].get("scope", "machine"),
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
    host = f"{before['cpus']} × {before['cpu_model']}"
    if before.get("scope") == "container":
        cpu = f"{cg.get('cpus') or before['cpus_usable']} CPUs (container limit; host {host})"
        ram = (
            f"{cg.get('memory_gb', 0):.1f} GB limit, {cg.get('memory_available_gb')} GB free"
            f" (host {before['memory_total_gb']} GB)"
        )
        disk = f"shared host volume, {before['disk_free_gb']} GB free ({before['disk_path']})"
        disk_use = "written under the run's folders"
        cpu_of = "of its limit"
    else:
        cpu, cpu_of = host, ""
        ram = f"{before['memory_total_gb']} GB, {before['memory_available_gb']} GB free"
        disk = f"{before['disk_total_gb']} GB, {before['disk_free_gb']} GB free ({before['disk_path']})"
        disk_use = "used"
    lines = [
        "| | Available | Used during the run |",
        "|---|---|---|",
        f"| CPU | {cpu} | mean {used.get('cpu_pct_mean')} %, peak {used.get('cpu_pct_peak')} % {cpu_of} |",
        f"| RAM | {ram} | peak {used.get('mem_used_gb_peak')} GB used (from {used.get('mem_used_gb_start')} GB),"
        f" lowest free {used.get('mem_available_gb_min')} GB |",
        f"| Disk | {disk} | peak {used.get('disk_used_gb_peak')} GB {disk_use}"
        f" (from {used.get('disk_used_gb_start')} GB) |",
        "",
        f"{before['compute']} ({before.get('scope', 'machine')}), {before['os']} {before['arch']}"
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
