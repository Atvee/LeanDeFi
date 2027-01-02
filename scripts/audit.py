"""Fail closed on proof stubs or transitive axioms outside Lean's classical base."""
import json
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

from targets import targets

ROOT = Path(__file__).resolve().parents[1]
V = ROOT / "verification"
E = ROOT / "evidence"
E.mkdir(exist_ok=True)
allowed = {"propext", "Classical.choice", "Quot.sound"}
claims = {}
for path in sorted([V / "LeanDeFi.lean", *(V / "LeanDeFi").rglob("*.lean")]):
    source = path.read_text()
    if re.search(r"\b(sorry|admit|axiom|sorryAx|native_decide)\b", source):
        raise SystemExit(f"Untrusted declaration or tactic in {path}")
    if "Generated" not in path.parts:
        for name in re.findall(r"^theorem\s+([a-zA-Z0-9_]+)", source, re.M):
            claims["LeanDeFi." + name] = str(path.relative_to(ROOT))
if not claims:
    raise SystemExit("No theorems detected")
rows = json.loads((ROOT / "research/registry.json").read_text())
contracts = targets(rows)
if len(contracts) != sum(r["status"] == "implementation_refinement_proved" for r in rows):
    raise SystemExit("Overlapping theorem names in registry")
if not contracts or not contracts.keys() <= claims.keys():
    raise SystemExit("Missing declared implementation contracts")
code = (ROOT / "scripts/inspect_contracts.lean").read_text()
code += "\n" + "".join(f"#print axioms {n}\n" for n in claims)
for theorem, target in contracts.items():
    if not all(re.fullmatch(r"[A-Za-z_][.A-Za-z_0-9]*", n) for n in (theorem, target)):
        raise SystemExit("Invalid declaration name")
    code += f"run_meta do reportContract ``{theorem} ``{target}\n"
with TemporaryDirectory(dir=V) as temp:
    script = Path(temp) / "Audit.lean"
    script.write_text(code)
    check = subprocess.run(["lake", "env", "lean", script], text=True, cwd=V,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    print(check.stdout)
    (E / "axioms.txt").write_text(check.stdout)
    check.check_returncode()
inspected = {}
for line in check.stdout.splitlines():
    if line.startswith("Contract "):
        fields = json.loads(line.removeprefix("Contract "))
        name = fields.pop("theorem")
        if name in inspected or contracts.get(name) != fields["target"]:
            raise SystemExit(f"Unexpected contract {name}")
        inspected[name] = fields
if inspected.keys() != contracts.keys():
    raise SystemExit("One or more registered conclusions were not inspected")
results = {}
for name, path in claims.items():
    pat = rf"'{re.escape(name)}' (?:does not depend on any axioms|depends on axioms:\s*\[([^\]]*)\])"
    match = re.search(pat, check.stdout)
    if not match:
        raise SystemExit(f"Missing axiom report for {name}")
    deps = {x.strip() for x in (match[1] or "").split(",") if x.strip()}
    if deps - allowed:
        raise SystemExit(f"{name} depends on {deps - allowed}")
    results[name] = {"file": path, "axioms": sorted(deps)}
(E / "proofs.json").write_text(json.dumps(results, indent=2) + "\n")
print(f"{len(results)} audited theorems")

(E / "contracts.json").write_text(json.dumps(inspected, indent=2, ensure_ascii=False) + "\n")
conditional = sum(bool(row["premises"]) for row in inspected.values())
print(f"{len(inspected)} elaborated contracts, {conditional} with top-level proof premises")
