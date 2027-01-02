"""Run controlled arithmetic variations on temporary copies. Never edit the checkout."""
from pathlib import Path
from tempfile import TemporaryDirectory
import shutil
import subprocess

root = Path(__file__).resolve().parents[1]
baseline = ["cargo", "test", "--locked", "--workspace", "--quiet"]
subprocess.run(baseline, cwd=root, check=True)
for old, new, test in [
    ("balance.checked_sub(amount)", "Some(balance.saturating_sub(amount))", "boundary_cases"),
    ("q.checked_add(1)", "q.checked_add(2)", "rounding_sandwich"),
    ("if r == 0 {", "if r != 0 {", "rounding_sandwich"),
    ("Receipt::Filled(b, a, g, out, paid)", "Receipt::Filled(b, a, out, g, paid)",
     "exact_output_retains_discrete_surplus_in_both_directions"),
    ("if dx > max_x {", "if dx >= max_x {", "rounded_contributions_are_inclusive_limits"),
    ("self.to_assets(s, Round::Up)", "self.to_assets(s, Round::Down)", "direction_and_conservation"),
    ("debit(old, amount)", "debit(old, 0)", "owner_debit_cannot_spend_other_claims"),
    ("post(book.balances, owner, mint, true)", "post(book.balances, 0, mint, true)",
     "equal_supply_does_not_identify_the_recipient"),
    ("post(debited, recipient, amount, true)", "post(debited, sender, amount, true)",
     "transfer_preserves_the_protocol_and_unrelated_accounts"),
    ("Action::Redeem(held)", "Action::Withdraw(held)", "redeem_in_shares_at_the_current_price"),
]:
    with TemporaryDirectory() as tmp:
        work = Path(tmp)
        for name in ["Cargo.toml", "Cargo.lock", "rust-toolchain.toml"]:
            shutil.copy2(root / name, work)
        shutil.copytree(root / "crates", work / "crates")
        hits = [p for p in work.glob("crates/*/src/*.rs") if old in p.read_text()]
        if len(hits) != 1 or hits[0].read_text().count(old) != 1:
            raise SystemExit("Variation did not identify exactly one site")
        hits[0].write_text(hits[0].read_text().replace(old, new))
        subprocess.run(baseline + ["--no-run"], cwd=work, check=True)
        result = subprocess.run(["cargo", "test", "--locked", "--workspace", test],
                                cwd=work, text=True, capture_output=True)
        if result.returncode == 0 or f"{test} ... FAILED" not in result.stdout:
            raise SystemExit(f"Unexpected outcome: {result.stdout} {result.stderr}")
        print(f"{test} rejected {new}")
