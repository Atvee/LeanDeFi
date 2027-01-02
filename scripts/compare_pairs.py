"""Check saved pair summaries and compare the six common stages across hosts."""
import argparse
from datetime import datetime
import json
from pathlib import Path
import re

from benchmark import summary
from replicate import CHECK

OBSERVATION_HASHES = ("testNames", "referenceSummaries", "proofInventory",
                      "generated", "registry", "pins")
CACHES = {"target", ".tools/aeneas", "verification/.lake/packages", "verification/.lake/build"}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def positive(value):
    return type(value) is int and value > 0


def fingerprint_check(observation):
    hashes = OBSERVATION_HASHES + (("contractInventory",) if "contractInventory" in observation else ())
    for name in hashes:
        require(re.fullmatch("[a-f0-9]{64}", observation[name]), f"Invalid digest {name}")
    for name in ("rustTests", "comparisons", "theorems", "operations", "contracts"):
        require(positive(observation[name]), f"Invalid count {name}")
    require(observation["contracts"] <= observation["operations"], "Contract count exceeds inventory")
    counts = observation["series"]
    require(counts and all(map(positive, counts)) and sum(counts) == observation["comparisons"],
            "Comparison series do not reconcile")


def validate_pass(record, revision, first):
    run = record["run"]
    require(run["completed"] is True and run["dirty"] is False, "Incomplete or dirty run")
    require(run["revision"] == revision, "Wrong revision")
    expected = (["setup"] if first else []) + [*CHECK, "benchmark"]
    stages = run["results"]
    require(run["requested"] == expected and [s["stage"] for s in stages] == expected,
            "Missing, duplicate or reordered stage")
    for stage in stages:
        require(stage["exit"] == 0 and positive(stage["elapsed_ns"])
                and stage["ru_maxrss"] >= 0
                and stage["user_s"] >= 0 and stage["system_s"] >= 0, "Invalid stage reading")
    flags = run["presentBefore"]
    require(set(flags) == CACHES and all(v is (not first) for v in flags.values()),
            "Unexpected project cache state")
    require(set(run["threads"]) == {"LEAN_NUM_THREADS", "CARGO_BUILD_JOBS"}
            and all(re.fullmatch("[1-9][0-9]*", str(n)) for n in run["threads"].values()),
            "Unknown thread limits")
    require(re.fullmatch("[a-f0-9]{64}", record["llbc"]), "Missing intermediate digest")
    bench = record["benchmark"]
    require(bench["operation"] == "mul_div_down" and bench["calls_per_sample"] == 1_000_000,
            "Unexpected timing workload")
    require(positive(bench["warmup_ns"]) and all(map(positive, bench["samples_ns"]))
            and summary(bench["samples_ns"]) == bench["summary_ns"], "Invalid timing distribution")
    if "contractInventory" in record["observations"] or "tools" in record:
        require("contractInventory" in record["observations"] and "tools" in record,
                "Missing tool or contract information")
        require(all(record["tools"].get(k) for k in ("rustc", "lean", "extractor"))
                and re.fullmatch("[a-f0-9]{64}", record["tools"]["bundle"]), "Missing tool identity")
    fingerprint_check(record["observations"])
    return {s["stage"]: s["elapsed_ns"] for s in stages}


def validate_pair(data):
    revision = data["revision"]
    require(re.fullmatch("[0-9a-f]{40}", revision), "Invalid commit")
    require(data["hardware"]["cpu"] and positive(data["hardware"]["memoryBytes"]), "Missing host")
    first, repeat = data["first"], data["repeat"]
    t0 = validate_pass(first, revision, True)
    t1 = validate_pass(repeat, revision, False)
    for key in ("system", "release", "machine", "python", "logicalCPUs", "threads"):
        require(first["run"][key] == repeat["run"][key], f"Changed {key}")
    require(first.get("tools") == repeat.get("tools"), "Changed toolchain")
    times = [datetime.fromisoformat(p["run"]["startedUTC"]) for p in (first, repeat)]
    require(all(t.tzinfo for t in times) and times[0] < times[1], "Invalid pass chronology")
    require(first["observations"] == repeat["observations"], "Results changed on repeat")
    return {"host": first["run"]["system"] + "/" + first["run"]["machine"],
            "setup_ns": t0["setup"],
            "first_ns": sum(t0[k] for k in CHECK), "repeat_ns": sum(t1[k] for k in CHECK),
            "first_verify_ns": t0["verify"], "repeat_verify_ns": t1["verify"],
            "intermediate_identical": first["llbc"] == repeat["llbc"]}


def compare(records):
    require(bool(records), "No pair supplied")
    results = [validate_pair(data) for data in records]
    base = records[0]
    for other in records[1:]:
        require(other["revision"] == base["revision"], "Cross-host revision mismatch")
        require(other["first"]["run"]["threads"] == base["first"]["run"]["threads"],
                "Cross-host thread limit mismatch")
        require(other["first"]["observations"] == base["first"]["observations"],
                "Cross-host evidence mismatch")
    return results


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("files", type=Path, nargs="+")
    parser.add_argument("--recheck", action="store_true",
                        help="Recount the original stage files at their matching source revision")
    parser.add_argument("--hosted", action="store_true",
                        help="Require one Linux x86_64 and one Darwin arm64 pair")
    args = parser.parse_args()
    pairs = [json.loads(path.read_text()) for path in args.files]
    reports = compare(pairs)
    if args.hosted:
        require(sorted(r["host"] for r in reports) == ["Darwin/arm64", "Linux/x86_64"],
                "Missing or duplicate hosted pair")
    if args.recheck:
        from pair import check_checkout, fingerprint
        for path, data in zip(args.files, pairs, strict=True):
            check_checkout(data["revision"])
            for key in ("first", "repeat"):
                directory = path.parent / key
                require(fingerprint(directory) == data[key]["observations"], "Log recount mismatch")
                require(json.loads((directory / "run.json").read_text()) == data[key]["run"],
                        "Run readings changed")
                for stage in data[key]["run"]["results"]:
                    reading = directory / (stage["stage"] + ".json")
                    require(json.loads(reading.read_text()) == stage, "Stage reading changed")
                translation = json.loads((directory / "translation.json").read_text())
                require(translation["llbc_sha256"] == data[key]["llbc"], "Intermediate changed")
                bench, = [json.loads(line.removeprefix("Benchmark "))
                          for line in (directory / "benchmark.log").read_text().splitlines()
                          if line.startswith("Benchmark ")]
                require(bench == data[key]["benchmark"], "Benchmark readings changed")
    for report in reports:
        print(json.dumps(report, sort_keys=True))


if __name__ == "__main__":
    main()
