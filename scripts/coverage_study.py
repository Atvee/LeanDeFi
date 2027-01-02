"""Compare Rust and reference workloads using one instrumented binary inventory."""
import json
import os
from pathlib import Path
import subprocess as sp
from tempfile import TemporaryDirectory

from replicate import ROOT, git

SOURCES = ROOT / "crates/ledger/src"
REPORT = ROOT / "evidence/coverage"
EXAMPLES = {"oracle", "quotes", "history", "limits", "flows", "ownership"}


def output(*args, env=None):
    return sp.check_output(args, cwd=ROOT, text=True, env=env).strip()


def metrics(export):
    # Use only the implementation, excluding tests, binaries and re-export crates.
    files = {}
    expected = {str(f.relative_to(ROOT)) for f in SOURCES.rglob("*.rs")}
    data, = export["data"]
    for record in data["files"]:
        path = (ROOT / record["filename"]).resolve()
        if not path.is_relative_to(SOURCES):
            continue
        key = str(path.relative_to(ROOT))
        if key in files:
            raise ValueError(f"Duplicate file in coverage export {key}")
        files[key] = {}
        for metric in ("lines", "regions"):
            counter = record["summary"][metric]
            hits, total = counter["covered"], counter["count"]
            if not 0 <= hits <= total or total == 0:
                raise ValueError(f"Bad {metric} counts in {key}")
            files[key][metric] = [hits, total]
    if files.keys() != expected:
        raise ValueError(f"Missing coverage sources {expected ^ files.keys()}")
    return files


def compare(results):
    rust, reference, union = (results[k] for k in ("rust", "reference", "combined"))
    if rust.keys() != reference.keys() or union.keys() != rust.keys():
        raise ValueError("Coverage sources differ")
    for name in union:
        for metric in ("lines", "regions"):
            (r, n), (d, m), (u, k) = (s[name][metric] for s in (rust, reference, union))
            if not (n == m == k and 0 <= max(r, d) <= u <= min(r + d, n) and min(r, d) >= 0):
                raise ValueError(f"Inconsistent {metric} counts in {name}")


def inventory(env):
    binaries = set()
    examples = set()
    for args in (["test", "--tests", "--no-run"], ["build", "--examples"]):
        logs = output("cargo", *args, "--workspace", "--locked", "--message-format=json", env=env)
        for line in logs.splitlines():
            artifact = json.loads(line)
            if not artifact.get("executable"):
                continue
            target = artifact["target"]
            if args[0] == "build":
                if "example" not in target["kind"] or target["name"] not in EXAMPLES:
                    continue
                examples.add(target["name"])
            elif not artifact["profile"]["test"]:
                continue
            binaries.add(artifact["executable"])
    if examples != EXAMPLES or len(binaries) <= len(examples):
        raise ValueError("Incomplete coverage binary inventory")
    return sorted(binaries)


def measure(work):
    rustc = output("rustc", "-vV")
    host, = [s.split()[1] for s in rustc.splitlines() if s.startswith("host:")]
    tools = Path(output("rustc", "--print", "sysroot")) / "lib/rustlib" / host / "bin"
    profdata, cov = (tools / name for name in ("llvm-profdata", "llvm-cov"))
    if not all(p.is_file() for p in (cov, profdata)):
        raise SystemExit("Install the matching tools with rustup component add llvm-tools-preview")
    env = dict(os.environ, CARGO_TARGET_DIR=str(work / "target"), CARGO_INCREMENTAL="0",
               RUSTFLAGS="-C instrument-coverage")
    env.pop("CARGO_ENCODED_RUSTFLAGS", None)
    binaries = inventory(env)
    profiles = {}
    for label, command in (
            ("rust", ["cargo", "test", "--workspace", "--tests", "--locked"]),
            ("reference", ["make", "reference"])):
        folder = work / label
        folder.mkdir()
        env["LLVM_PROFILE_FILE"] = str(folder / "%m-%p.profraw")
        sp.run(command, cwd=ROOT, env=env, check=True)
        profiles[label] = sorted(folder.glob("*.profraw"))
        if not profiles[label]:
            raise ValueError(f"No raw profiles from {label}")
    profiles["combined"] = profiles["rust"] + profiles["reference"]
    objects = [binaries[0], *(arg for binary in binaries[1:] for arg in ("-object", binary))]
    results = {}
    for label, files in profiles.items():
        profile = work / f"{label}.profdata"
        sp.run([profdata, "merge", "-sparse", *files, "-o", profile], check=True)
        args = [*objects, f"-instr-profile={profile}"]
        export = json.loads(output(cov, "export", "-summary-only", *args))
        results[label] = metrics(export)
        report = output(cov, "show", "-use-color=false", "-show-line-counts-or-regions",
                        *args, *sorted(SOURCES.rglob("*.rs")))
        (REPORT / f"{label}.txt").write_text(report + "\n")
    compare(results)
    return dict(revision=git("rev-parse", "HEAD"), dirty=git("status", "--porcelain") != "",
                rustc=rustc, llvm=output(cov, "--version"), binaries=len(binaries), results=results)


if __name__ == "__main__":
    REPORT.mkdir(exist_ok=True, parents=True)
    with TemporaryDirectory() as tmp:
        data = measure(Path(tmp))
    (REPORT / "study.json").write_text(json.dumps(data, indent=2) + "\n")
    print("Coverage " + json.dumps(data, separators=(",", ":")))
