"""Collect paired observations without changing or deleting any existing cache."""
from datetime import datetime, timezone
import hashlib
import json
import platform
import re
import shutil
import subprocess
import sys

from benchmark import summary
from replicate import CHECK, ROOT, execute, git

EVIDENCE = ROOT / "evidence"
SHARED = (*CHECK, "benchmark")
FRESH = ("target", ".tools/aeneas", "verification/.lake", "verification/LeanDeFi/Generated")


def sha(path):
    with path.open("rb") as fp:
        return hashlib.file_digest(fp, "sha256").hexdigest()


def hardware():
    if platform.system() == "Darwin":
        def sysctl(field):
            return subprocess.check_output(["sysctl", "-n", field], text=True).strip()
        return {"cpu": sysctl("machdep.cpu.brand_string"), "memoryBytes": int(sysctl("hw.memsize"))}
    if platform.system() == "Linux":
        cpu = next((row.split(":", 1)[1].strip()
                    for row in open_text("/proc/cpuinfo").splitlines()
                    if row.startswith("model name")), platform.machine())
        kib = int(re.search(r"MemTotal:\s+(\d+)", open_text("/proc/meminfo"))[1])
        return {"cpu": cpu, "memoryBytes": kib * 1024}
    raise SystemExit("Supported measurements require Linux or macOS.")


def open_text(name):
    from pathlib import Path
    return Path(name).read_text()


def check_checkout(revision):
    if not revision or git("rev-parse", "HEAD") != revision or git("status", "--porcelain") != "":
        raise ValueError("The study requires a clean checkout at the same revision throughout.")


def fingerprint(folder):
    tests = (folder / "test.log").read_text()
    proof = (folder / "verify.log").read_text()
    names = sorted(re.findall(r"^test (\S+) \.\.\. ok$", tests, re.M))
    lines = [s for s in tests.splitlines() if re.search(
        r"\b(matched|fixed_positive|live_pairs|portfolios)=", s)]
    counts = [int(m[1]) for m in re.finditer(r"\bmatched=(\d+)", tests)]
    audit = json.loads((folder / "proofs.json").read_text())
    registry = re.search(r"^(\d+) registered operations, (\d+) implementation contracts, "
                         r"(\d+) theorem declarations$", proof, re.M)
    if not names or not counts or not audit or not registry or len(audit) != int(registry[3]):
        raise ValueError("Incomplete Rust, reference or Lean observations")
    if f"{len(audit)} audited theorems" not in proof:
        raise ValueError("Missing proof audit")
    translation = json.loads((folder / "translation.json").read_text())
    generated = sha(folder / "Ledger.lean")
    if (translation["identical_translations"] != 2 or translation["generated_sha256"] != generated
            or (folder / "Ledger.lean").read_text().rstrip() !=
            (ROOT / "verification/snapshots/Ledger.lean").read_text().rstrip()):
        raise ValueError("Translation did not reproduce the reviewed snapshot")
    def digest(value):
        return hashlib.sha256(json.dumps(value, sort_keys=True).encode()).hexdigest()
    return dict(rustTests=len(names), testNames=digest(names), comparisons=sum(counts),
                referenceSummaries=digest(lines), series=counts, theorems=len(audit),
                proofInventory=digest(audit), generated=generated,
                operations=int(registry[1]), contracts=int(registry[2]),
                registry=sha(ROOT / "research/registry.json"), pins=sha(ROOT / "versions.json"))


def measure(folder, stages, revision):
    check_checkout(revision)
    disk = shutil.disk_usage(ROOT).free
    status = execute(stages, folder, capture=True)
    if status:
        raise SystemExit(status)
    check_checkout(revision)
    for name in ("translation.json", "proofs.json", "axioms.txt"):
        shutil.copyfile(EVIDENCE / name, folder / name)
    shutil.copyfile(ROOT / "verification/LeanDeFi/Generated/Ledger.lean", folder / "Ledger.lean")
    bench, = [json.loads(line.removeprefix("Benchmark "))
              for line in (folder / "benchmark.log").read_text().splitlines()
              if line.startswith("Benchmark ")]
    if summary(bench["samples_ns"]) != bench["summary_ns"]:
        raise ValueError("Benchmark summary mismatch")
    run = json.loads((folder / "run.json").read_text())
    return dict(run=run, benchmark=bench, freeBeforeBytes=disk,
                freeAfterBytes=shutil.disk_usage(ROOT).free,
                llbc=json.loads((folder / "translation.json").read_text())["llbc_sha256"],
                observations=fingerprint(folder))


def main():
    revision = git("rev-parse", "HEAD")
    check_checkout(revision)
    existing = [p for p in FRESH if (ROOT / p).exists()]
    if existing:
        raise SystemExit(f"Use a new checkout for a pair. Found existing paths {existing}")
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    folder = EVIDENCE / "pairs" / stamp
    cpu = hardware()
    print(f"Pair directory {folder}", flush=True)
    first = measure(folder / "first", ("setup", *SHARED), revision)
    repeat = measure(folder / "repeat", SHARED, revision)
    if first["observations"] != repeat["observations"]:
        raise ValueError("The verification or test evidence differs between passes")
    data = dict(revision=revision, hardware=cpu, first=first, repeat=repeat)
    (folder / "pair.json").write_text(json.dumps(data, indent=2) + "\n")
    print("Pair " + json.dumps(data, separators=(",", ":")), flush=True)


if __name__ == "__main__":
    sys.exit(main())
