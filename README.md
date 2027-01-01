# LeanDeFi

**Checked Rust arithmetic and machine-checked Lean 4 contracts for financial state transitions.**

LeanDeFi is a reproducible research engine for synthetic balances, constant-product swaps and tokenized vault accounting. Its central question is which financial guarantees survive the transition from exact mathematics to bounded Rust arithmetic.

A debit illustrates the distinction. Rust's memory safety still permits a developer to choose saturating subtraction. That would quietly accept an overdraft. LeanDeFi specifies exactly when to reject and checks that contract against the function produced from the Rust crate by Charon and Aeneas.

[CI runs](https://github.com/Atvee/LeanDeFi/actions?query=branch%3Abuild%2Fliquidity-refinement) · [Evidence](research/vault-refinement.md) · [Verification matrix](research/verification-matrix.md) · [Mathematics](docs/mathematical-model.md) · [License](LICENSE)

## Run it

Start with rustup, Python 3.11+, Make and Git. The Rust workspace has no third-party Cargo dependencies.

```bash
git clone -b build/liquidity-refinement https://github.com/Atvee/LeanDeFi.git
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

Amounts are integers in smallest units. The pool retains the gross input, uses 997 effective units for the quote and returns a new state only if the output meets the minimum. The [simulation](crates/leandefi-amm/examples/pool.rs) prints reserve and product changes.

To inspect a longer history, run `cargo run --locked -q -p leandefi-amm --example history > history.csv`. The [Python replay](tests/liquidity.py) checks all 4,096 states during `make test`. It compares the reserve product per squared share across deposits and withdrawals, where the ordinary product can decrease.

## What the evidence covers

| Layer | Result |
|---|---|
| [ledger](crates/ledger/src/lib.rs) | Checked balance operations, transfer, paired issuance and widened arithmetic. The trade entry point settles either order type in both directions. |
| [math](crates/leandefi-math/src/lib.rs) | Re-exports ledger arithmetic. Signed conversion and decimal rescaling have total value and error contracts. |
| [AMM](crates/leandefi-amm/src/lib.rs) | All seven public pool methods have implementation contracts. Across swaps, mints and burns the pool maintains positive reserves and supply, preserves the configured rate and never decreases the reserve product per squared share under the stated commit rule. |
| [vault](crates/leandefi-vault/src/lib.rs) | All five public vault methods have implementation contracts. Every accepted change conserves the two reported flows. A valid history keeps assets and shares either both positive or both zero. |

The [current experiment](research/vault-refinement.md) recorded 113 audited theorems and 25 passing Rust tests. Independent references checked 37,175 arithmetic and transfer cases, 3,600 trades, 4,096 successive pool states, 3,711 independent liquidity requests and 3,520 vault cases. All 31 registered public operations have a contract against generated Lean code, subject to each statement’s hypotheses. The denominator includes getters and protocol wrappers. The [historical baseline](research/experimental-results.md) provides a comparison. See the [machine-readable registry](research/registry.json) for the preconditions and limits of each claim.

## Inspect a proof

1. Read the [natural-number specification](verification/LeanDeFi/Specifications/Ledger.lean).
2. Compare the [Rust code](crates/ledger/src/lib.rs) with its [generated snapshot](verification/snapshots/Ledger.lean).
3. Follow the [checked arithmetic proof](verification/LeanDeFi/Refinement/Ledger.lean) into [transfer histories](verification/LeanDeFi/Refinement/Transfer.lean) and [swap refinement](verification/LeanDeFi/AMM/Refinement.lean).
4. Follow [widened division](verification/LeanDeFi/Refinement/Wide.lean) into [the exact-input policy](verification/LeanDeFi/AMM/Input.lean) and [exact-output minimality](verification/LeanDeFi/AMM/Cost.lean).
5. Inspect [settlement](verification/LeanDeFi/AMM/Settlement.lean) and [mixed order histories](verification/LeanDeFi/AMM/Mixed.lean). Compare the [liquidity model](verification/LeanDeFi/AMM/Liquidity.lean) with the [vault accounting lemmas](verification/LeanDeFi/Vault/Accounting.lean).
6. Check [the sign guard and decimal table](verification/LeanDeFi/Refinement/Conversions.lean) against [the numeric specifications](verification/LeanDeFi/Specifications/Wide.lean).
7. Compare the [public pool methods](crates/ledger/src/pool.rs) and [liquidity rules](verification/LeanDeFi/Specifications/LP.lean). Follow [the two liquidity contracts](verification/LeanDeFi/AMM/LPRefinement.lean) and [public order contracts](verification/LeanDeFi/AMM/Pool.lean) into [the public history theorem](verification/LeanDeFi/AMM/PoolHistory.lean).
8. Read the [vault action specification](verification/LeanDeFi/Specifications/Vault.lean), [generated-code contracts](verification/LeanDeFi/Vault/Refinement.lean) and [conservation proof](verification/LeanDeFi/Vault/History.lean).

This implementation makes no claims about compiled binary equivalence, external asset transfers, economic solvency, participant authorization or live deployment. Use synthetic assets only. See [the trust boundary](docs/threat-model.md) and [limitations](research/limitations.md).

## Research and contribution

[Architecture and decision log](docs/architecture.md) · [Literature review](research/literature-review.md) · [Questions](research/research-questions.md) · [Evaluation protocol](research/methodology.md) · [Roadmap](ROADMAP.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md)
