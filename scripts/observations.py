"""Recount archived observations. This checks the report, not the original run."""
from ast import literal_eval
import json
from pathlib import Path
import re
import sys

from benchmark import summary


def recount(data):
    tests = data["tests"]
    if len(set(tests)) != len(tests):
        raise ValueError("Ambiguous test inventory")
    # The initial archive predates separate proof controls and registry counts.
    if "theoremAxioms" in data:
        axioms = data["theoremAxioms"]
        registry = (None, None)
        oracles = [data["differential"]]
        rust_controls, proof_controls = len(data["negative_controls"]), None
    else:
        axioms = data["axioms"]
        registry = tuple(map(int, re.findall(r"\d+", data["registryAtRun"])))
        if len(axioms) != int(data["audit"].split()[0]) or registry[2] != len(axioms):
            raise ValueError("Inconsistent theorem counts")
        oracles = data["oracle"]
        rust_controls, proof_controls = len(data["rustControls"]), len(data["leanControls"])
    for name, dependencies in axioms.items():
        if set(dependencies) - {"propext", "Quot.sound", "Classical.choice"}:
            raise ValueError(f"Unexpected dependency of {name}")
    comparisons = 0
    rows = {}
    for line in oracles:
        count = int(re.search(r"\bmatched=(\d+)", line)[1])
        comparisons += count
        label = line.split()[0]
        if label in rows:
            raise ValueError(f"Duplicate comparison series {label}")
        rows[label] = count
        if label in {"Ownership", "Transfers", "Entitlements"}:
            outcomes = literal_eval(line[line.index("{"):])
            if sum(outcomes.values()) != count:
                raise ValueError(f"Inconsistent outcome counts for {label}")
    result = dict(registered=registry[0], contracts_at_run=registry[1],
                  audited=len(axioms), rust_tests=len(tests), comparisons=comparisons,
                  rust_controls=rust_controls, proof_controls=proof_controls)
    if "Transfers" in rows:
        rates = {}
        for line in data["rates"]:
            label, pairs, counts = re.fullmatch(
                r"(\w+) live_pairs=(\d+) residuals=(\{.*\})", line).groups()
            actions = literal_eval(counts)
            if (set(actions) != {"deposit", "mint", "withdraw", "redeem"}
                    or min(actions.values()) < 1 or label in rates
                    or max(int(pairs), sum(actions.values())) > rows[label]):
                raise ValueError(f"Inconsistent rate observations for {label}")
            rates[label] = (int(pairs), sum(actions.values()))
        if rates.keys() != {"Ownership", "Transfers"}:
            raise ValueError("Expected both account histories")
        result["live_pairs"] = sum(n for n, _ in rates.values())
        result["residuals"] = sum(n for _, n in rates.values())
    if "Entitlements" in rows:
        totals = {}
        for line in data["fixedHoldings"]:
            key, fixed, increased = re.fullmatch(
                r"(\w+) fixed_positive=(\d+) increased=(\d+)", line).groups()
            if key in totals or not 0 <= int(increased) <= int(fixed) <= rows[key] * 8:
                raise ValueError("Inconsistent holder comparison counts")
            totals[key] = int(fixed), int(increased)
        if totals.keys() != {"Ownership", "Transfers"}:
            raise ValueError("Missing fixed holding comparisons")
        result["fixed_positive"] = sum(n for n, _ in totals.values())
        result["increased"] = sum(n for _, n in totals.values())
        portfolios, changed, gap = map(int, re.fullmatch(
            r"Exit orders portfolios=(\d+) different_allocations=(\d+) max_gap=(\d+)",
            data["exitOrders"]).groups())
        if not 0 <= changed <= portfolios or gap >= 8 or portfolios * 36 > rows["Entitlements"]:
            raise ValueError("Inconsistent exit order counts")
        result.update(portfolios=portfolios, changed=changed, max_gap=gap)
    if "replication" in data:
        run = data["replication"]
        stages = run["results"]
        if (run["revision"] != data["revision"] or not run["completed"]
                or run["requested"] != [row["stage"] for row in stages]
                or not stages or any(row["exit"] or row["elapsed_ns"] <= 0 for row in stages)):
            raise ValueError("Incomplete or mismatched stage report")
        result["stages"] = len(stages)
    if "benchmark" in data:
        bench = data["benchmark"]
        stats = summary(bench["samples_ns"])
        if stats != bench["summary_ns"] or min(bench["samples_ns"]) <= 0:
            raise ValueError("Inconsistent timing samples")
        result["summary_ns"] = stats
    return result


if __name__ == "__main__":
    if len(sys.argv) == 1:
        raise SystemExit("Usage: python3 scripts/observations.py FILE.json [FILE.json ...]")
    for arg in sys.argv[1:]:
        record = json.loads(Path(arg).read_text())
        print(record["revision"][:7], json.dumps(recount(record), sort_keys=True))
