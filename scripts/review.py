"""Build a reviewer index from inspected declarations, never from guessed assumptions."""
import argparse
import json
from pathlib import Path
import re

from replicate import ROOT, git
from targets import targets

SNAPSHOT = "verification/snapshots/Ledger.lean"


def locate(path, pattern):
    matches = [n for n, line in enumerate((ROOT / path).read_text().splitlines(), 1)
               if re.match(pattern, line)]
    if len(matches) != 1:
        raise ValueError(f"Expected a unique declaration in {path} for {pattern}")
    return f"{path}#L{matches[0]}"


def render(revision, contracts, files):
    rows = json.loads((ROOT / "research/registry.json").read_text())
    if {n: c["target"] for n, c in contracts.items()} != targets(rows):
        raise ValueError("Audit targets and registry differ")
    if revision and not re.fullmatch(r"[a-f0-9]{40}", revision):
        raise ValueError("Invalid revision")
    prefix = f"https://github.com/Atvee/LeanDeFi/blob/{revision}/" if revision else "../"
    gated = sum(bool(item["premises"]) for item in contracts.values())
    lines = [
        "# Reviewing the public contracts", "",
        f"Source revision {revision or 'local checkout'}. "
        f"Of {len(contracts)} result theorems, {gated} have explicit top-level proof "
        "premises. A dash means there are no such binders. Types, definitions, "
        "conditions inside the result, caller obligations and translation assumptions still apply.",
        "",
        "For each row, compare the Rust inputs and error order with the translated definition. "
        "Follow the linked theorem into its result relation and check every branch. "
        "For composite operations also check the delegated contract. Record the revision, "
        "reviewer, conclusion and any discrepancies separately. This generated index "
        "does not record human approval.",
        "",
        f"Compare the [verification matrix]({prefix}research/verification-matrix.md) "
        "for success conditions. A theorem may prove a refusal when a success condition fails.",
    ]
    for component in dict.fromkeys(r["component"] for r in rows):
        lines += ["", "## " + component, "",
                  "| Rust function | Translation | Result theorem | Proof premises |",
                  "|---|---|---|---|"]
        for r in rows:
            if r["component"] != component:
                continue
            fn = r["rust_function"]
            name = f"LeanDeFi.{fn}_refines"
            if name not in contracts:
                continue
            entry = contracts[name]
            symbol = entry["target"].removeprefix("Ledger.")
            proof = name.removeprefix("LeanDeFi.")
            rust = locate(r["source"], rf"^\s*pub fn {re.escape(fn)}\b")
            generated = locate(SNAPSHOT, rf"^def {re.escape(symbol)}\b")
            decl = locate(files[name], rf"^theorem {re.escape(proof)}\b")
            premises = ", ".join("\x60" + " ".join(t.split()).replace("|", r"\|") + "\x60"
                                 for t in entry["premises"]) or "—"
            lines.append(f"| [{fn}]({prefix}{rust}) | [{symbol}]({prefix}{generated}) | "
                         f"[{proof}]({prefix}{decl}) | {premises} |")
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / "evidence/review.md")
    args = parser.parse_args()
    audit = json.loads((ROOT / "evidence/contracts.json").read_text())
    proofs = json.loads((ROOT / "evidence/proofs.json").read_text())
    revision = git("rev-parse", "HEAD") if git("status", "--porcelain") == "" else None
    args.output.write_text(render(revision, audit, {k: v["file"] for k, v in proofs.items()}))
    print(f"Review index includes {len(audit)} contracts")
