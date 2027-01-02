"""Run the verification stages serially and retain per-stage resource readings."""
import argparse
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import platform
import resource
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
CHECK = ("fmt", "lint", "build", "test", "docs", "verify")
FULL = ("setup", *CHECK, "variations", "proof-variation", "benchmark")


def git(*args):
    run = subprocess.run(["git", *args], cwd=ROOT, text=True, capture_output=True)
    return run.stdout.strip() if run.returncode == 0 else None


def context(stages):
    status = git("status", "--porcelain")
    flags = ("CARGO_BUILD_JOBS", "LEAN_NUM_THREADS")
    paths = ("target", ".tools/aeneas", "verification/.lake/packages",
             "verification/.lake/build")
    return {
        "startedUTC": datetime.now(timezone.utc).isoformat(),
        "revision": git("rev-parse", "HEAD"),
        "dirty": bool(status) if status is not None else None,
        "system": platform.system(), "release": platform.release(),
        "machine": platform.machine(), "logicalCPUs": os.cpu_count(),
        "python": platform.python_version(),
        "threads": {k: os.getenv(k) for k in flags},
        "presentBefore": {p: (ROOT / p).is_dir() for p in paths},
        "requested": list(stages), "completed": False, "results": [],
    }


def stage(target, destination):
    # One worker per command avoids leaking the previous children's high-water mark.
    start = time.perf_counter_ns()
    run = subprocess.run([os.environ.get("MAKE", "make"), target], cwd=ROOT)
    elapsed = time.perf_counter_ns() - start
    usage = resource.getrusage(resource.RUSAGE_CHILDREN)
    data = {"stage": target, "exit": run.returncode, "elapsed_ns": elapsed,
            "ru_maxrss": usage.ru_maxrss,
            "user_s": usage.ru_utime, "system_s": usage.ru_stime}
    destination.write_text(json.dumps(data) + "\n")


def execute(stages, directory, *, capture=False):
    report = context(stages)
    directory.mkdir(parents=True, exist_ok=False)
    path = directory / "run.json"
    path.write_text(json.dumps(report, indent=2) + "\n")
    print(f"Recording {path}", flush=True)
    for name in stages:
        reading = directory / f"{name}.json"
        worker = [sys.executable, __file__, "--worker", name, "--destination", reading]
        if capture:
            print(f"Starting {name}", flush=True)
            with (directory / f"{name}.log").open("wb") as log:
                subprocess.run(worker, cwd=ROOT, check=True, stdout=log, stderr=subprocess.STDOUT)
        else:
            subprocess.run(worker, cwd=ROOT, check=True)
        data = json.loads(reading.read_text())
        report["results"].append(data)
        path.write_text(json.dumps(report, indent=2) + "\n")
        if data["exit"]:
            if capture:
                tail = (directory / f"{name}.log").read_text(errors="replace")[-4000:]
                print(tail, file=sys.stderr)
            print(f"Failed stage {name}, see {path}", file=sys.stderr)
            return data["exit"]
    report["completed"] = True
    path.write_text(json.dumps(report, indent=2) + "\n")
    print("Replication " + json.dumps(report, separators=(",", ":")), flush=True)
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--full", action="store_true")
    parser.add_argument("--worker", choices=FULL, help=argparse.SUPPRESS)
    parser.add_argument("--destination", type=Path, help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.worker:
        stage(args.worker, args.destination)
        return 0
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    return execute(FULL if args.full else CHECK, ROOT / "evidence" / "runs" / stamp)


if __name__ == "__main__":
    raise SystemExit(main())
