"""Reject independently extracted changes using the original Lean contracts."""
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
    lib = ledger / "src/lib.rs"
    module_name = function.partition(".")[0]
    src = ledger / f"src/{module_name}.rs" if module_name in {"pool", "vault", "positions"} else lib
    if src.read_text().count(old) != 1:
        raise SystemExit(f"Unexpected mutation site for {label}")
    src.write_text(src.read_text().replace(old, new))
    llbc = work / "ledger.llbc"
    names = re.findall(r"^pub fn (\w+)", lib.read_text(), re.M)
    roots = [f"--start-from=crate::{name}" for name in names]
    roots.extend(["--start-from=crate::pool", "--start-from=crate::vault", "--start-from=crate::positions"])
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
    # Recompile exactly the import closure that depends on the altered ledger.
    # A direct import replacement alone would leave higher-level proofs linked
    # to the original definitions via their imported helper lemmas.
    modules = {"LeanDeFi.Generated.Ledger": "Variation"}

    def relink(source):
        def resolve(match):
            name = match[1]
            if name not in modules:
                base = (v / (name.replace(".", "/") + ".lean")).read_text()
                changed = relink(base)
                if changed == base:
                    modules[name] = name
                else:
                    renamed = f"Support{len(modules)}"
                    path = work / (renamed + ".lean")
                    path.write_text(changed)
                    sp.run(command + ["-o", path.with_suffix(".olean"), path],
                           cwd=v, env=env, check=True)
                    modules[name] = renamed
            return "import " + modules[name]
        return re.sub(r"^import (LeanDeFi\.[\w.]+)$", resolve, source, flags=re.M)

    original = (v / f"LeanDeFi/{module}.lean").read_text()
    contract = work / "Contract.lean"
    changed = relink(original)
    if changed == original:
        raise SystemExit("Target contract has no dependency on the altered module")
    contract.write_text(changed)
    run = sp.run(command + [contract], cwd=v, env=env, text=True,
                 stdout=sp.PIPE, stderr=sp.STDOUT)
    start = original[:original.index("theorem " + theorem)].count("\n") + 1
    end = "theorem " + next_theorem if next_theorem else "end LeanDeFi"
    stop = original[:original.index(end)].count("\n") + 1
    errors = [int(n) for n in re.findall(r"Contract.lean:(\d+):\d+: error", run.stdout)]
    if (run.returncode == 0 or not errors or not all(start <= n < stop for n in errors)
            or clue not in run.stdout or "unknownIdentifier" in run.stdout):
        raise SystemExit(f"Expected only a {theorem} mismatch. Got:\n" + run.stdout)
    (root / f"evidence/proof-{label}.txt").write_text(run.stdout)
    print(f"Negative control: {theorem} rejected {new} after successful extraction and elaboration.")


for case in [
    ("variation", "balance.checked_sub(amount)", "balance.checked_add(amount)", "debit",
     "U64.checked_add", "Refinement/Ledger", "debit_refines", "credit_refines", "checked_add"),
    ("ceiling", "q.checked_add(1)", "q.checked_add(2)", "finish",
     "U128.checked_add q 2#u128", "Refinement/Wide", "finish_refines", "mul_div_refines", "2#u128"),
    ("orientation", "Receipt::Filled(b, a, g, out, paid)", "Receipt::Filled(b, a, out, g, paid)",
     "trade", "ok (Receipt.Filled b a out g paid)", "AMM/Settlement", "trade_refines", None,
     "Filled"),
    ("mint-limit", "if dx > max_x {", "if dx >= max_x {", "pool.Pool.deposit",
     "if x >= max_x", "AMM/LPRefinement", "deposit_refines", None, "mx"),
    ("vault-mint", "self.to_assets(s, Round::Up)", "self.to_assets(s, Round::Down)",
     "vault.Vault.apply", "to_assets self s Round.Down", "Vault/Refinement",
     "apply_refines", None, "Up"),
    ("owner-burn", "debit(old, amount)", "debit(old, 0)", "positions.post",
     "debit old 0#u64", "Refinement/Ownership", "post_refines", "package_post", "0#u64"),
    ("recipient", "post(book.balances, owner, mint, true)", "post(book.balances, 0, mint, true)",
     "positions.provide", "post book.balances 0#usize mint true", "Refinement/Books",
     "provide_refines", "remove_refines", "0#usize"),
    ("transfer", "post(debited, recipient, amount, true)", "post(debited, sender, amount, true)",
     "positions.transfer_shares", "post next sender amount true", "Refinement/ShareTransfer",
     "transfer_shares_refines", "transfer_succeeds", "dst"),
    ("redemption", "Action::Redeem(held)", "Action::Withdraw(held)", "positions.redeem_all",
     "transact book owner (Action.Withdraw held)", "Refinement/Redemption",
     "redeem_all_refines", "redemption_step", "Withdraw"),
]:
    with TemporaryDirectory() as temp:
        check(Path(temp), *case)
