"""Reject two independently extracted changes using the original Lean contracts."""
import os
from pathlib import Path
import re
import shutil
import subprocess as sp
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
v = root / "verification"
tools = root / ".tools/aeneas"


def check(work, label, old, new, function, emitted, module, theorem, next_theorem, clue):
    for name in ["Cargo.toml", "Cargo.lock", "rust-toolchain.toml"]:
        shutil.copy2(root / name, work)
    shutil.copytree(root / "crates", work / "crates")
    ledger = work / "crates/ledger"
    src = ledger / "src/lib.rs"
    if src.read_text().count(old) != 1:
        raise SystemExit(f"Unexpected mutation site for {label}")
    src.write_text(src.read_text().replace(old, new))
    llbc = work / "ledger.llbc"
    names = re.findall(r"^pub fn (\w+)", src.read_text(), re.M)
    roots = [f"--start-from=crate::{name}" for name in names]
    sp.run([tools / "charon", "cargo", "--preset=aeneas", "--sysroot=default", *roots,
            f"--dest-file={llbc}", "--", "--lib", "--locked"], cwd=ledger, check=True)
    sp.run([tools / "aeneas", "-backend", "lean", llbc, "-dest", work,
            "-namespace", "Ledger"], cwd=work, check=True)
    generated, = work.glob("*.lean")
    code = generated.rename(work / "Variation.lean")
    body = code.read_text().split("def " + function + "\n", 1)[-1].split("\n/--", 1)[0]
    if emitted not in body:
        raise SystemExit(f"Mutation did not reach the translated {function}")
    command = ["lake", "env", "lean", f"--root={work}"]
    env = dict(os.environ, LEAN_PATH=str(work) + os.pathsep + os.getenv("LEAN_PATH", ""))
    sp.run(command + ["-o", work / "Variation.olean", code], cwd=v, env=env, check=True)
    original = (v / f"LeanDeFi/Refinement/{module}.lean").read_text()
    contract = work / "Contract.lean"
    contract.write_text(original.replace("import LeanDeFi.Generated.Ledger", "import Variation"))
    run = sp.run(command + [contract], cwd=v, env=env, text=True,
                 stdout=sp.PIPE, stderr=sp.STDOUT)
    start = original[:original.index("theorem " + theorem)].count("\n") + 1
    stop = original[:original.index("theorem " + next_theorem)].count("\n") + 1
    errors = [int(n) for n in re.findall(r"Contract.lean:(\d+):\d+: error", run.stdout)]
    if (run.returncode == 0 or not errors or not all(start <= n < stop for n in errors)
            or clue not in run.stdout or "unknownIdentifier" in run.stdout):
        raise SystemExit(f"Expected only a {theorem} mismatch. Got:\n" + run.stdout)
    (root / f"evidence/proof-{label}.txt").write_text(run.stdout)
    print(f"Negative control: {theorem} rejected {new} after successful extraction and elaboration.")


for case in [
    ("variation", "balance.checked_sub(amount)", "balance.checked_add(amount)", "debit",
     "U64.checked_add", "Ledger", "debit_refines", "credit_refines", "checked_add"),
    ("ceiling", "q.checked_add(1)", "q.checked_add(2)", "finish",
     "U128.checked_add q 2#u128", "Wide", "finish_refines", "mul_div_refines", "2#u128"),
]:
    with TemporaryDirectory() as temp:
        check(Path(temp), *case)
