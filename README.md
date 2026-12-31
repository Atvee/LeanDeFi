# LeanDeFi

**Checked Rust arithmetic and machine-checked Lean 4 contracts for financial state transitions.**

LeanDeFi is a reproducible research engine for synthetic balances, constant-product swaps and tokenized vault accounting. Its central question is which financial guarantees survive the transition from exact mathematics to bounded Rust arithmetic.

A debit illustrates the distinction. Rust's memory safety still permits a developer to choose saturating subtraction. That would quietly accept an overdraft. LeanDeFi specifies exactly when to reject and checks that contract against the function produced from the Rust crate by Charon and Aeneas.

[CI runs](https://github.com/Atvee/LeanDeFi/actions?query=branch%3Abuild%2Fverified-arithmetic) · [Evidence](research/experimental-results.md) · [Verification matrix](research/verification-matrix.md) · [Mathematics](docs/mathematical-model.md) · [License](LICENSE)

## Run it

Start with rustup, Python 3.11+, Make and Git. The Rust workspace has no third-party Cargo dependencies.

```bash
git clone -b build/verified-arithmetic https://github.com/Atvee/LeanDeFi.git
cd LeanDeFi
make build test
make simulate
```

With [elan](https://github.com/leanprover/elan), tar and curl available, reproduce the implementation proofs.

```bash
make setup
make check
make variations
make proof-variation
make benchmark
```

Setup obtains the pinned tools and the math cache. After installation, `make verify` re-extracts the Rust kernel twice, checks it against the reviewed snapshot, compiles the Lean modules and audits the axioms. See the [verification guide](docs/verification-guide.md) for the Linux CI configuration and [developer guide](docs/developer-guide.md) for a memory-constrained Mac.

## Try a swap

```rust
use leandefi_amm::{Pool, Side};

let pool = Pool::new(100_000, 200_000, 30).unwrap();
let fill = pool.swap(Side::X, 1_000, 1_950).unwrap();
assert_eq!((fill.fee, fill.output), (3, 1_974));
assert_eq!(fill.pool.state(), (101_000, 198_026, 100_000, 30));
```

Amounts are integers in smallest units. The pool retains the gross input, uses 997 effective units for the quote and returns a new state only if the output clears the minimum. The [simulation](crates/leandefi-amm/examples/pool.rs) prints reserve and product changes.

## What the evidence covers

| Layer | Result |
|---|---|
| [ledger](crates/ledger/src/lib.rs) | Seven extracted functions. Addition, subtraction, multiplication, division, transfer and paired issuance have option-level refinement contracts. The swap update has a successful-domain theorem. |
| [math](crates/leandefi-math/src/lib.rs) | u128 multiply-divide, fixed point, decimal rescaling, percentages, basis points and checked conversion. Rust tests and separate mathematical rounding laws. |
| [AMM](crates/leandefi-amm/src/lib.rs) | Two directions, exact input and output, fees, slippage limits, aggregate liquidity issuance and withdrawals. Selected generated reserve arithmetic and restricted histories are proved. Wrapper decisions and LP operations are tested. |
| [vault](crates/leandefi-vault/src/lib.rs) | Deposit, mint, withdraw, redeem and directional conversion. Paired credit is linked to generated code. Price and rounding laws concern the model. Dispatch and ownership are outside that proof. |

The [baseline](research/evidence/dae9e8c.json) records 37 checked theorems, 12 Rust tests and 25,260 exact-reference comparisons. A theorem count includes auxiliary lemmas. It is not an operation count. See the [machine-readable registry](research/registry.json) for the preconditions and limits of each claim.

## Inspect a proof

1. Read the [natural-number specification](verification/LeanDeFi/Specifications/Ledger.lean).
2. Compare the [Rust code](crates/ledger/src/lib.rs) with its [generated snapshot](verification/snapshots/Ledger.lean).
3. Follow the [checked arithmetic proof](verification/LeanDeFi/Refinement/Ledger.lean) into [transfer histories](verification/LeanDeFi/Refinement/Transfer.lean) and [swap refinement](verification/LeanDeFi/AMM/Refinement.lean).
4. Check the [swap history relation](verification/LeanDeFi/AMM/History.lean) and [share accounting lemmas](verification/LeanDeFi/Vault/Accounting.lean). Read their assumptions before citing a result.

This implementation makes no claims about compiled binary equivalence, external asset transfers, economic solvency, participant authorization or live deployment. Use synthetic assets only. See [the trust boundary](docs/threat-model.md) and [limitations](research/limitations.md).

## Research and contribution

[Architecture and decision log](docs/architecture.md) · [Literature review](research/literature-review.md) · [Questions](research/research-questions.md) · [Evaluation protocol](research/methodology.md) · [Roadmap](ROADMAP.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md)
