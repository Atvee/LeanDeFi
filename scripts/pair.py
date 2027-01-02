"""Collect paired observations without changing or deleting any existing cache."""
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import platform
import re
import shutil
import subprocess
import sys

from benchmark import summary
from compare_pairs import compare
from targets import targets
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
                    for row in Path("/proc/cpuinfo").read_text().splitlines()
                    if row.startswith("model name")), platform.machine())
        kib = int(re.search(r"MemTotal:\s+(\d+)", Path("/proc/meminfo").read_text())[1])
        return {"cpu": cpu, "memoryBytes": kib * 1024}
    raise SystemExit("Supported measurements require Linux or macOS.")


def tool_versions():
    def read(cwd, *args):
        return subprocess.check_output(args, cwd=cwd, text=True).strip()
    pins = json.loads((ROOT / "versions.json").read_text())
    rust = read(ROOT, "rustc", "-V")
    lean = read(ROOT / "verification", "lean", "--version")
    if rust.split()[1] != pins["rust"] or pins["lean"].split(":v")[1] not in lean:
        raise ValueError("Unexpected Rust or Lean toolchain")
    return {"rustc": rust, "lean": lean, "extractor": read(ROOT, "rustc", "+" + pins["charonRust"], "-V"),
            "bundle": (ROOT / ".tools/aeneas/.digest").read_text()}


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
    for prefix, filename in (("source", "lib"), ("positions", "positions"),
                             ("pool", "pool"), ("vault", "vault")):
        if translation[prefix + "_sha256"] != sha(ROOT / f"crates/ledger/src/{filename}.rs"):
            raise ValueError(f"Translation source changed for {filename}")
    if translation["llbc_sha256"] != sha(folder / "ledger.llbc"):
        raise ValueError("Intermediate file differs from translation record")
    generated = sha(folder / "Ledger.lean")
    if (translation["identical_translations"] != 2 or translation["generated_sha256"] != generated
            or (folder / "Ledger.lean").read_text().rstrip() !=
            (ROOT / "verification/snapshots/Ledger.lean").read_text().rstrip()):
        raise ValueError("Translation did not reproduce the reviewed snapshot")
    contracts = json.loads((folder / "contracts.json").read_text())
    expected = targets(json.loads((ROOT / "research/registry.json").read_text()))
    if ({k: c["target"] for k, c in contracts.items()} != expected
            or not expected.keys() <= audit.keys() or len(expected) != int(registry[2])):
        raise ValueError("Contract record does not match the registry and proof audit")

    def digest(value):
        return hashlib.sha256(json.dumps(value, sort_keys=True).encode()).hexdigest()
    return dict(rustTests=len(names), testNames=digest(names), comparisons=sum(counts),
                referenceSummaries=digest(lines), series=counts, theorems=len(audit),
                proofInventory=digest(audit), contractInventory=digest(contracts), generated=generated,
                operations=int(registry[1]), contracts=int(registry[2]),
                registry=sha(ROOT / "research/registry.json"), pins=sha(ROOT / "versions.json"))


def measure(folder, stages, revision):
    check_checkout(revision)
    disk = shutil.disk_usage(ROOT).free
    status = execute(stages, folder, capture=True)
    if status:
        raise SystemExit(status)
    check_checkout(revision)
    for name in ("translation.json", "proofs.json", "axioms.txt", "contracts.json", "review.md", "ledger.llbc"):
        shutil.copyfile(EVIDENCE / name, folder / name)
    shutil.copyfile(ROOT / "verification/LeanDeFi/Generated/Ledger.lean", folder / "Ledger.lean")
    bench, = [json.loads(line.removeprefix("Benchmark "))
              for line in (folder / "benchmark.log").read_text().splitlines()
              if line.startswith("Benchmark ")]
    if summary(bench["samples_ns"]) != bench["summary_ns"]:
        raise ValueError("Benchmark summary mismatch")
    run = json.loads((folder / "run.json").read_text())
    return dict(run=run, benchmark=bench, tools=tool_versions(), freeBeforeBytes=disk,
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
    check_checkout(revision)
    data = dict(revision=revision, hardware=cpu, first=first, repeat=repeat)
    compare([data])
    (folder / "pair.json").write_text(json.dumps(data, indent=2) + "\n")
    print("Pair " + json.dumps(data, separators=(",", ":")), flush=True)


if __name__ == "__main__":
    sys.exit(main())
