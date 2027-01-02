"""Check each Lean module in import order with the backend supplied in the release."""
from pathlib import Path
import os
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
os.chdir(ROOT / "verification")
build = Path(".lake/build/lib/lean")
if not (ROOT / ".tools/aeneas/backends/lean/.lake/build/lib/lean/Aeneas.olean").exists():
    print("No precompiled backend. Building the pinned backend from source.", flush=True)
    subprocess.run(["lake", "build", "Aeneas"], check=True)
modules = [
    "LeanDeFi/Specifications/Ledger",
    "LeanDeFi/Invariants/Ledger",
    "LeanDeFi/Arithmetic/Rounding",
    "LeanDeFi/AMM/Model",
    "LeanDeFi/AMM/Inverse",
    "LeanDeFi/Specifications/Cost",
    "LeanDeFi/Generated/Ledger",
    "LeanDeFi/Specifications/Wide",
    "LeanDeFi/Refinement/Wide",
    "LeanDeFi/Refinement/Conversions",
    "LeanDeFi/Refinement/Ledger",
    "LeanDeFi/Refinement/Transfer",
    "LeanDeFi/AMM/Refinement",
    "LeanDeFi/Vault/Accounting",
    "LeanDeFi/Specifications/Swap",
    "LeanDeFi/AMM/Input",
    "LeanDeFi/AMM/Cost",
    "LeanDeFi/Specifications/Settlement",
    "LeanDeFi/AMM/Settlement",
    "LeanDeFi/AMM/History",
    "LeanDeFi/AMM/Mixed",
    "LeanDeFi/AMM/Liquidity",
    "LeanDeFi/Specifications/LP",
    "LeanDeFi/AMM/LPRefinement",
    "LeanDeFi/AMM/Pool",
    "LeanDeFi/AMM/PoolHistory",
    "LeanDeFi/Specifications/Vault",
    "LeanDeFi/Vault/Refinement",
    "LeanDeFi/Vault/History",
    "LeanDeFi/Specifications/Ownership",
    "LeanDeFi/Specifications/ShareTransfer",
    "LeanDeFi/Invariants/Ownership",
    "LeanDeFi/Refinement/Ownership",
    "LeanDeFi/Refinement/Books",
    "LeanDeFi/Invariants/ShareTransfer",
    "LeanDeFi/Refinement/ShareTransfer",
    "LeanDeFi/Invariants/Books",
    "LeanDeFi/Vault/Backing",
    "LeanDeFi/Vault/Live",
    "LeanDeFi/Specifications/Entitlement",
    "LeanDeFi/Vault/Entitlement",
    "LeanDeFi/Refinement/Redemption",
    "LeanDeFi/Vault/Reachability",
    "LeanDeFi/Vault/ExitHistory",
    "LeanDeFi/Vault/Schedule",
    "LeanDeFi",
]
started = time.perf_counter()
failed = False
for module in modules:
    out = build / (module + ".olean")
    out.parent.mkdir(parents=True, exist_ok=True)
    out.unlink(missing_ok=True)
    print(f"Checking {module}", flush=True)
    result = subprocess.run(["lake", "env", "lean", "-o", out, module + ".lean"])
    failed |= bool(result.returncode)
print(f"Lean module checks: {len(modules)} modules in {time.perf_counter() - started:.3f} s")
sys.exit(int(failed))
