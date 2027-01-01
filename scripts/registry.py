"""Validate the status registry against source, theorem names and optionally audit evidence."""
import json
from pathlib import Path
import re
import sys

base = Path(__file__).resolve().parents[1]
research = base / "research"
rows = json.loads((research / "registry.json").read_text())
entries = set()
# Protocol re-exports share their implementation with the translated ledger.
roots = {
    "positions": ("crates/ledger/src/positions.rs", "Ledger.positions."),
    "ledger": ("crates/ledger/src/lib.rs", "Ledger."),
    "leandefi-vault": ("crates/ledger/src/vault.rs", "Ledger.vault.Vault."),
    "leandefi-amm": ("crates/ledger/src/pool.rs", "Ledger.pool.Pool."),
}
snapshot = (base / "verification/snapshots/Ledger.lean").read_text()
decls = {}
for path in (base / "verification/LeanDeFi").rglob("*.lean"):
    if "Generated" not in path.parts:
        for name in re.findall(r"^theorem\s+(\w+)", path.read_text(), re.M):
            if "LeanDeFi." + name in decls:
                raise SystemExit(f"Duplicate theorem name {name}")
            decls["LeanDeFi." + name] = str(path.relative_to(base))
matrix = [
    "# Verification matrix", "",
    "The status covers only the named Rust function. A model lemma alone does not grant implementation coverage. Full assumptions, tests and limits are in [registry.json](registry.json).",
    "", "| Component | Rust function | Specification | Success condition | Status | Related theorems |",
    "|---|---|---|---|---|---|",
]
for r in rows:
    key = (r["component"], r["rust_function"])
    if key in entries:
        raise SystemExit(f"Duplicate {key}")
    entries.add(key)
    for k in ("method", "preconditions", "limitations", "specification", "assumptions", "tests"):
        if not r[k]:
            raise SystemExit(f"Empty field {key} {k}")
    if r["status"] not in {"implemented", "tested", "implementation_refinement_proved", "partially_verified"}:
        raise SystemExit(f"Unknown status for {key}")
    if r["status"] == "implementation_refinement_proved":
        name = key[1] + "_refines"
        claim = "LeanDeFi." + name
        if key[0] not in roots or claim not in r["theorems"] or claim not in decls:
            raise SystemExit(f"Unlinked claim {key}")
        # A naming convention alone cannot distinguish a model-only statement.
        proof = (base / decls[claim]).read_text()
        statement = proof.split("theorem " + name, 1)[1].split(":=", 1)[0]
        source, prefix = roots[key[0]]
        symbol = prefix + key[1]
        if r["source"] != source or not re.search(
                r"^def " + re.escape(symbol.removeprefix("Ledger.")) + r"\b", snapshot, re.M):
            raise SystemExit(f"Invalid extraction target for {key}")
        if not re.search(r"\b" + re.escape(symbol) + r"\b", statement):
            raise SystemExit(f"Missing generated symbol in {name}")
    if not all((base / t).is_file() for t in r["tests"]):
        raise SystemExit(f"Missing test source {key}")
    for t in r["theorems"]:
        if t not in decls:
            raise SystemExit(f"Unknown theorem {t}")
    if not re.search(r"pub fn " + re.escape(key[1]) + r"\b", (base / r["source"]).read_text()):
        raise SystemExit(f"Missing Rust definition {key}")
    names = ", ".join(f"`{x[9:]}`" for x in r["theorems"]) or "—"
    matrix.append("| " + " | ".join([key[0], f"`{key[1]}`", r["specification"],
                                      r["preconditions"], r["status"], names]) + " |")
public = {(p.parents[1].name, fn) for p in base.glob("crates/*/src/lib.rs")
          for fn in re.findall(r"pub fn (\w+)", p.read_text())}
public.update(("leandefi-amm", name) for name in re.findall(
    r"^    pub fn (\w+)", (base / "crates/ledger/src/pool.rs").read_text(), re.M))
public.update(("leandefi-vault", name) for name in re.findall(
    r"^    pub fn (\w+)", (base / "crates/ledger/src/vault.rs").read_text(), re.M))
public.update(("positions", name) for name in re.findall(
    r"^pub fn (\w+)", (base / "crates/ledger/src/positions.rs").read_text(), re.M))
if entries != public:
    raise SystemExit(f"Registry mismatch {entries ^ public}")
if "--evidence" in sys.argv:
    proofs = json.loads((base / "evidence/proofs.json").read_text())
    if {k: r["file"] for k, r in proofs.items()} != decls:
        raise SystemExit("The audit and theorem inventory disagree")
matrix_path = research / "verification-matrix.md"
expected = "\n".join(matrix) + "\n"
if "--check" in sys.argv:
    if matrix_path.read_text() != expected:
        raise SystemExit("Regenerate matrix with python3 scripts/registry.py")
else:
    matrix_path.write_text(expected)
contracts = sum(r["status"] == "implementation_refinement_proved" for r in rows)
print(f"{len(entries)} registered operations, {contracts} implementation contracts, "
      f"{len(decls)} theorem declarations")

for doc in [*base.glob("*.md"), *research.glob("*.md"), *(base / "docs").glob("*.md")]:
    for href in re.findall(r"\]\(([^)]+)\)", doc.read_text()):
        if href.startswith(("https://", "http://", "#")):
            continue
        if not (doc.parent / href.split("#")[0]).exists():
            raise SystemExit(f"Broken documentation link in {doc}: {href}")
