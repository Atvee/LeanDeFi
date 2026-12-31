"""Translate a wrong debit on a disposable workspace. The original proof must fail."""
import os
from pathlib import Path
import re
import shutil
import subprocess as sp
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
v = root / "verification"
tools = root / ".tools/aeneas"
with TemporaryDirectory() as temp:
    work = Path(temp)
    for name in ["Cargo.toml", "Cargo.lock", "rust-toolchain.toml"]:
        shutil.copy2(root / name, work)
    shutil.copytree(root / "crates", work / "crates")
    ledger = work / "crates/ledger"
    src = ledger / "src/lib.rs"
    old = "balance.checked_sub(amount)"
    if src.read_text().count(old) != 1:
        raise SystemExit("Unexpected debit implementation")
    src.write_text(src.read_text().replace(old, "balance.checked_add(amount)"))
    llbc = work / "ledger.llbc"
    names = re.findall(r"^pub fn (\w+)", src.read_text(), re.M)
    roots = [f"--start-from=crate::{name}" for name in names]
    sp.run([tools / "charon", "cargo", "--preset=aeneas", "--sysroot=default", *roots,
            f"--dest-file={llbc}", "--", "--lib", "--locked"], cwd=ledger, check=True)
    sp.run([tools / "aeneas", "-backend", "lean", llbc, "-dest", work,
            "-namespace", "Ledger"], cwd=work, check=True)
    generated, = work.glob("*.lean")
    code = generated.rename(work / "Variation.lean")
    if "U64.checked_add" not in code.read_text().split("def debit")[1].split("def product")[0]:
        raise SystemExit("Mutation did not reach the translated debit")
    command = ["lake", "env", "lean", f"--root={work}"]
    env = dict(os.environ, LEAN_PATH=str(work) + os.pathsep + os.getenv("LEAN_PATH", ""))
    sp.run(command + ["-o", work / "Variation.olean", code], cwd=v, env=env, check=True)
    original = (v / "LeanDeFi/Refinement/Ledger.lean").read_text()
    contract = work / "Contract.lean"
    contract.write_text(original.replace("import LeanDeFi.Generated.Ledger", "import Variation"))
    run = sp.run(command + [contract], cwd=v, env=env, text=True,
                 stdout=sp.PIPE, stderr=sp.STDOUT)
    start = original[:original.index("theorem debit_refines")].count("\n") + 1
    stop = original[:original.index("theorem credit_refines")].count("\n") + 1
    errors = [int(n) for n in re.findall(r"Contract.lean:(\d+):\d+: error", run.stdout)]
    if (run.returncode == 0 or not errors or not all(start <= n < stop for n in errors)
            or "unsolved goals" not in run.stdout or "checked_add" not in run.stdout):
        raise SystemExit("Expected only a debit contract mismatch. Got:\n" + run.stdout)
    (root / "evidence/proof-variation.txt").write_text(run.stdout)
    print("Negative control: the translated addition compiled and the debit proof rejected it.")
