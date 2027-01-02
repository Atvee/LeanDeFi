# LeanDeFi

**Checked Rust arithmetic and machine-checked Lean 4 contracts for financial state transitions.**

LeanDeFi is a reproducible research engine for synthetic balances, constant-product swaps and tokenized vault accounting with indexed share balances. Its central question is which financial guarantees survive the transition from exact mathematics to bounded Rust arithmetic.

A debit illustrates the distinction. Rust's memory safety still permits a developer to choose saturating subtraction. That would quietly accept an overdraft. LeanDeFi specifies exactly when to reject and checks that contract against the function produced from the Rust crate by Charon and Aeneas.

[CI runs](https://github.com/Atvee/LeanDeFi/actions?query=branch%3Abuild%2Fvault-entitlements) · [Evidence](research/entitlement-results.md) · [Verification matrix](research/verification-matrix.md) · [Mathematics](docs/mathematical-model.md) · [License](LICENSE)

## Run it

Start with rustup, Python 3.11+, Make and Git. The Rust workspace has no third-party Cargo dependencies. These commands check out the measured revision. The reporting commit adds the study and updates the matrix.

```bash
git clone https://github.com/Atvee/LeanDeFi.git
cd LeanDeFi
git switch --detach c8c3d34089792d413d7b5119e3c71920b22626e9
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

For a complete measurement run, use `make replicate`. It runs setup, the six checks, both variation suites and the benchmark. See the [host protocol](research/methodology.md#host-replication) for interpreting per-stage resource readings.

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

## Why track each owner?

Suppose a pool starts with 30 X, 60 Y and 30 shares. The founder in slot 2 owns 29 shares. One share stays locked. Minting five shares for another participant brings the total to 35. Crediting the wrong person can preserve that total exactly.

```rust
use ledger::positions::{open_pool, provide, remove, snapshot, transfer_shares};
use ledger::PositionError;

let pool = open_pool::<3>(30, 60, 0, 2).unwrap();
let (next, dx, dy) = provide(pool, 1, 5, 5, 10).unwrap();
assert_eq!((dx, dy), (5, 10));
assert_eq!(snapshot(next).1, [0, 5, 29]);
assert_eq!(remove(next, 0, 1), Err(PositionError::InsufficientShares));

let moved = transfer_shares(next, 1, 0, 3).unwrap();
assert_eq!(snapshot(moved).0, snapshot(next).0);
assert_eq!(snapshot(moved).1, [3, 2, 29]);
```

The [indexed API](crates/ledger/src/positions.rs) combines the aggregate proposal and the account change in one immutable result. Keep the input on error. The caller must authenticate the supplied index. The lower-level pool and vault methods remain available for aggregate calculations. See the [worked vault example](docs/developer-guide.md#follow-an-owned-vault-withdrawal) for a withdrawal after a donation.

## How much does a holder receive?

A vault holding ten asset units has three outstanding shares. Two holders own two shares and one share. Independent full exits quoted at that snapshot pay six and three units. If the two-share holder exits first, the second receives four. Reversing the order pays the one-share holder three and leaves seven for the other. Both orders exhaust the ten units.

Use [the replay](docs/developer-guide.md#compare-a-quoted-exit-with-an-actual-exit) to compare hypothetical and committed calls. For any nonempty reconciled book with $k$ positive balances, simultaneous quotes leave at most $k-1$ whole asset units unquoted. For any exit-only history ending at zero supply, the returned payouts exactly exhaust the starting assets.

## What the evidence covers

| Layer | Result |
|---|---|
| [ledger](crates/ledger/src/lib.rs) | Checked balance operations, transfer, paired issuance and widened arithmetic. The trade entry point settles either order type in both directions. |
| [math](crates/leandefi-math/src/lib.rs) | Re-exports ledger arithmetic. Signed conversion and decimal rescaling have total value and error contracts. |
| [AMM](crates/leandefi-amm/src/lib.rs) | All seven public pool methods have implementation contracts. Across swaps, mints and burns the pool maintains positive reserves and supply, preserves the configured rate and never decreases the reserve product per squared share under the stated commit rule. |
| [vault](crates/leandefi-vault/src/lib.rs) | All five public vault methods have implementation contracts. Every accepted change conserves the two reported flows. Across a valid owned interval with continuously positive supply, assets per share never fall. Full exit ends the interval. |
| [positions](crates/ledger/src/positions.rs) | Indexed owner balances reconcile with pool supply minus one locked share and with all outstanding vault shares. A transfer preserves protocol state and moves precisely the funded shares. A donation changes backing while preserving claims. |

The [holder redemption study](research/entitlement-results.md) records **183 audited Lean theorems, 38 Rust tests and 90,535 comparisons and replay steps**. Each of the 41 [registered operations](research/registry.json) has a contract over generated Lean code under its stated hypotheses. This count includes getters and wrappers. It measures the public API inventory. The [historical baseline](research/experimental-results.md) and [ownership study](research/ownership-results.md) show how that inventory changed.

## Inspect a proof

1. Read the [natural-number specification](verification/LeanDeFi/Specifications/Ledger.lean).
2. Compare the [Rust code](crates/ledger/src/lib.rs) with its [generated snapshot](verification/snapshots/Ledger.lean).
3. Follow the [checked arithmetic proof](verification/LeanDeFi/Refinement/Ledger.lean) into [transfer histories](verification/LeanDeFi/Refinement/Transfer.lean) and [swap refinement](verification/LeanDeFi/AMM/Refinement.lean).
4. Follow [widened division](verification/LeanDeFi/Refinement/Wide.lean) into [the exact-input policy](verification/LeanDeFi/AMM/Input.lean) and [exact-output minimality](verification/LeanDeFi/AMM/Cost.lean).
5. Inspect [settlement](verification/LeanDeFi/AMM/Settlement.lean) and [mixed order histories](verification/LeanDeFi/AMM/Mixed.lean). Compare the [liquidity model](verification/LeanDeFi/AMM/Liquidity.lean) with the [vault accounting lemmas](verification/LeanDeFi/Vault/Accounting.lean).
6. Check [the sign guard and decimal table](verification/LeanDeFi/Refinement/Conversions.lean) against [the numeric specifications](verification/LeanDeFi/Specifications/Wide.lean).
7. Compare the [public pool methods](crates/ledger/src/pool.rs) and [liquidity rules](verification/LeanDeFi/Specifications/LP.lean). Follow [the two liquidity contracts](verification/LeanDeFi/AMM/LPRefinement.lean) and [public order contracts](verification/LeanDeFi/AMM/Pool.lean) into [the public history theorem](verification/LeanDeFi/AMM/PoolHistory.lean).
8. Read the [vault action specification](verification/LeanDeFi/Specifications/Vault.lean), [generated-code contracts](verification/LeanDeFi/Vault/Refinement.lean) and [conservation proof](verification/LeanDeFi/Vault/History.lean).
9. Trace the [array update](verification/LeanDeFi/Refinement/Ownership.lean) through [account-aware returns](verification/LeanDeFi/Refinement/Books.lean) and [owned histories](verification/LeanDeFi/Invariants/Books.lean).
10. Follow the [share transfer contract](verification/LeanDeFi/Refinement/ShareTransfer.lean) from one generated operation to the [balance equations](verification/LeanDeFi/Invariants/ShareTransfer.lean). Compare the [one-step rounding bound](verification/LeanDeFi/Vault/Backing.lean) with the [interval theorem](verification/LeanDeFi/Vault/Live.lean).
11. Compare [individual entitlements](verification/LeanDeFi/Vault/Entitlement.lean), [generated redemption results](verification/LeanDeFi/Refinement/Redemption.lean), [reachable states](verification/LeanDeFi/Vault/Reachability.lean) and [sequential exits](verification/LeanDeFi/Vault/ExitHistory.lean).

This implementation makes no claims about compiled binary equivalence, external asset transfers, economic solvency, participant authorization or live deployment. Use synthetic assets only. See [the trust boundary](docs/threat-model.md) and [limitations](research/limitations.md).

## Research and contribution

[Architecture and decision log](docs/architecture.md) · [Literature review](research/literature-review.md) · [Questions](research/research-questions.md) · [Evaluation protocol](research/methodology.md) · [Roadmap](ROADMAP.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md)
