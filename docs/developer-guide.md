# Developer guide

## Work on an 8 GB Apple Silicon machine

Use the normal Rust workflow for rapid edits and reserve extraction for changes to the ledger or proofs. Set `CARGO_BUILD_JOBS=1 LEAN_NUM_THREADS=1 make check` to limit concurrency. Close memory-heavy applications during the first build. Prefer the upstream cache and the bundled backend. A full Mathlib rebuild can be expensive. Allow roughly 20–30 GB of free disk as a planning margin for two compilers, Lean, cached dependencies and temporary downloads. This is not a measured minimum. Check actual usage with `du -sh .tools verification/.lake target ~/.elan ~/.rustup`. The Mac configuration has not been benchmarked.

## Read a transition like a Foundry invariant

Start with the before-state and amount. In the pool test the old state stays available because Pool is Copy. Each method consumes a small value and returns a new value or a typed error. A caller decides whether to retain the new value. The implementation never mutates a pool behind a shared reference. Private fields keep a user from constructing an inconsistent pool through an ordinary struct literal.

The distinction between `Option` and `Result` is intentional. In debit, there is only one rejection reason. The protocol wrapper has distinct capacity, dust, slippage and balance failures. Returning an enum makes these cases visible in tests. Rust's memory guarantees cannot decide whether mint should round up.

To investigate a failed case, replay the Rust test with `cargo test --locked --test pool -- --nocapture`. For the independent oracle run `python3 tests/differential.py`. For example, feed a row directly with `printf 'md 11 3 5 1\n' | cargo run --locked -q -p leandefi-math --example oracle`. The last flag selects ceiling rounding, so the answer is 7.

## How Lean closes the gap

The proposition `Refines p spec` depends on a concrete program and a mathematical option value. Its proof supplies a witness from the actual execution and proves that the witness maps to the specified value. This is a practical example of dependent types. The trace relation indexes its constructors by initial state, input list and final state. Induction therefore retains the information needed to relate adjacent steps.

- Use `rw` to substitute one established equality at a time and `simp` to normalize the generated success branches.
- Use `omega` for linear natural-number constraints. Treat variable products as separate terms unless a multiplication lemma connects them.
- Use `nlinarith` after exposing the identities relating products and bounded subtraction. Use `field_simp` for the exact rational invariant only after proving the denominator nonzero.
- Compare `floor_bounds` and `floor_rational`. The first works with integers, so executable tests can check it without floating point. The second uses casts and ordered-field division to express economic error.

## Exercises for a research review

1. Explain why setting the output to zero preserves the product inequality yet violates exact quotation. Identify which theorem rules it out.
2. Use two input units and a 7,500 bps fee to explain why net input becomes zero. Explain why the reserve calculation alone could succeed while the exact-input policy returns dust.
3. Try a share ratio of 10 to 3. Explain why withdrawing 9 assets is rejected even though assets are sufficient.
4. Explain why `x + gross` needs a range check while `y × net` can always be calculated in the larger register. With $x=2$, $y=2^{64}-1$ and $g=e=2$, work through the old and new implementations.

## Trace one exact-output order

For $x=y=100$, a request for 8 output units at 30 bps needs 9 effective input units and 10 gross. With 9 gross, only 8 effective units reach pricing. The floor of $800/108$ is 7. With 10 gross the output is the floor of $900/109$, which is 8. A spending limit of 9 must reject. Try `cargo test --locked -p ledger inverse_limits_and_overflow` and read the [inverse pricing proof](../verification/LeanDeFi/AMM/Inverse.lean). Its crucial step is a general equivalence between a bound on a ceiling quotient and a multiplication inequality.

Use `python3 tests/quotes.py` to exercise both public pool directions with an independent reference. It computes a ceiling on the remaining reserve and solves inverse pricing by binary search. A reported mismatch contains the full input row. Feed it to `cargo run --locked -q -p leandefi-amm --example quotes`, for instance with `printf 'out X 100 100 30 8 10\n' | cargo run --locked -q -p leandefi-amm --example quotes`. The seven result columns are X, Y, shares, fee rate, gross input, output and retained fee.

## Read a receipt and defend a history proof

Start with 100 X and 2 Y. The buyer supplies Y, requests one X and will pay up to two Y. At one basis point the required gross is two and the fee rounds up to one. Pricing with one effective Y would permit 33 X. Exact output releases only one X, so the new balances in original order are 99 X and 4 Y. The retained 32 X belong to the pool. Run `cargo test --locked -p ledger exact_output_retains_discrete_surplus_in_both_directions`.

Now imagine the balances are correct but the receipt reports one input and two output. The product is unchanged by this reporting mistake. Read `trade_refines` to see why the proof still fails. Its conclusion uses a witness for a concrete returned receipt and requires equality of all five projected fields. The `Side::Y` branch changes only reserve order. The proof splits on the returned enum, so even the error cases have to agree.

Finally, compare `trade_history` and `lp_history`. The induction step for swaps composes product inequalities. With liquidity changes, the middle state's share supply must be positive so its square can be cancelled. Try deriving that cancellation for an empty pool. This explains both the locked share and the domain of the separate liquidity theorem.

## Follow one mint across the proof boundary

Start from three X, seven Y and three shares. Minting two shares costs two X and five Y because the second leg rounds 14/3 upward. Four Y is too little. A limit of five is sufficient. Burning the two shares immediately returns two X and four Y, leaving the pool with three X, eight Y and three shares. Both roundings favor the remaining shares.

```bash
cargo test --locked -p leandefi-amm --test limits
printf 'mint 3 7 37 0 2 2 5\nmint 3 7 37 0 2 2 4\n' | cargo run --locked -q -p leandefi-amm --example limits
python3 tests/limits.py
```

Each row starts afresh. The fields are operation, X, Y, fee in basis points, optional preliminary trade (0 for none, 1 for X input, 2 for Y input), share count and the two spending limits. A preliminary trade uses 100 units with minimum one. A burn ignores the two limits. The reply gives both reserves, supply, rate and absolute transfers or a typed refusal.

The proof of `deposit_refines` splits on representability before user limits. A contribution might exceed a register even when the requested share count fits. The proof projects a register to a natural number with `.val`. An existential witness ties the mathematical answer to an actual returned register. At the history level `PublicPoolStep` is indexed by the two snapshots. Its constructors require evidence that a generated call returned the result used in the step. The induction covers arbitrarily long finite histories, including those with rejected calls.

## Trace a vault exit

Run `printf 'withdraw 10 3 9\nwithdraw 10 3 10\n' | cargo run --locked -q -p leandefi-vault --example flows`. Each fixture supplies the action, current assets, current shares and requested amount. The first result is InvalidTotals. The second gives zero balances and reports 10 assets and 3 shares. Try the full grid with `python3 tests/vault.py`.

Start with [the pricing contract](../verification/LeanDeFi/Vault/Refinement.lean). The signed-flow reference and the unsigned model reach the same rounding decision by different routes. In Lean, `Books` connects a mathematical outcome to a normal return of the translated code. In the [invariant proof](../verification/LeanDeFi/Vault/History.lean), the equation for a successful return rules out each refusal constructor. Substituting the remaining witness into the model conservation law gives an equation about the actual amounts in the Rust change record.

## Follow an owned vault withdrawal

Use the ledger crate directly when an example needs indexed claims.

```rust
use ledger::positions::{donate, open_vault, snapshot, transact};
use ledger::{Action, PositionError};

let b = open_vault::<2>();
let (b, _, _) = transact(b, 0, Action::Deposit(2)).unwrap();
let (b, _, _) = transact(b, 1, Action::Mint(1)).unwrap();
let b = donate(b, 7).unwrap();
assert_eq!(snapshot(b).1, [2, 1]);
assert_eq!(transact(b, 1, Action::Withdraw(4)),
           Err(PositionError::InsufficientShares));
let (q, assets, shares) = transact(b, 0, Action::Withdraw(4)).unwrap();
assert_eq!((assets, shares), (4, 2));
assert_eq!(snapshot(q).1, [0, 1]);
assert_eq!(snapshot(q).0.totals(), (6, 1));
```

The shadowed binding `b` holds each accepted snapshot. Because these concrete snapshots implement Copy, the old value remains available after a refusal. The caller must not install two successes computed from the same stale input. The array length is a compile-time parameter. The selected index is a runtime input, so the guard must establish that both the read and the write are in range.

Run `cargo test --locked -p ledger --test positions` for targeted checks. To see a sequence of six requests, run the following from the workspace root.

```bash
printf 'deposit 0 2 0\nmint 1 1 0\ndonate 0 7 0\nwithdraw 1 4 0\nwithdraw 0 4 0\nredeem 1 1 0\n' |
  cargo run --locked -q -p ledger --example ownership
python3 tests/ownership.py
```

The [replay binary](../crates/ledger/examples/ownership.rs) accepts four fields per line. They are operation, index, amount and limit. For `lp_send` and `vault_send` the fourth field is the destination index. The first receipt amount echoes the moved shares. A donation ignores index and limit. For swaps, even indices select X input and odd indices Y input. `provide` uses the same maximum for both contributions. With eight slots per book, indices 8 and 9 exercise errors. Each output row has 26 comma-separated fields. The first four are status and three transfer fields. The next six are X, Y, LP supply, pool rate, vault assets and vault supply. The last sixteen are all LP balances followed by all vault balances. Error rows report zero flows. The [reference](../tests/ownership.py) reconstructs balances from signed changes of aggregate supply and checks the entire row.

## Transfer shares and reset a vault

```bash
cargo test --locked -p ledger --test share_transfers
printf 'deposit 0 3 0\ndonate 0 7 0\nvault_send 0 3 1\nredeem 1 3 0\ndeposit 0 1 0\n' |
  cargo run --locked -q -p ledger --example ownership
```

Read columns 9 and 10 as assets and supply. The pairs are (3,3), (10,3), (10,3), (0,0) and (1,1). Columns 19 and 20 show the first two vault holders. The third row changes who can redeem all three shares while leaving the price untouched. The fourth ends the first interval. The last starts a fresh one.

The implementation moves the generic aggregate field into the returned value. No clone of that field is required. The fixed array is passed by value into each posting. A failed second posting exposes no intermediate array to the caller. The concrete pool and vault snapshots implement Copy, which allows the caller to retain the prior snapshot for use on failure. This does not serialize writers.

## Compare a quoted exit with an actual exit

```bash
cargo test --locked -p ledger --test entitlements
printf 'deposit 0 3 0\nvault_send 0 1 1\ndonate 0 7 0\nprobe 0 0 0\nprobe 1 0 0\nexit 0 0 0\nexit 1 0 0\n' |
  cargo run --locked -q -p ledger --example ownership
python3 tests/entitlements.py
```

Both `probe` and `exit` call [redeem_all](../crates/ledger/src/positions.rs). The caller supplies only the slot. The replay ignores its last two input fields. The output shows the candidate post-state in both cases. After printing a probe, the replay restores the saved input book. After an exit, it retains the candidate on success. This is possible because the concrete fixed-width book implements Copy. The probe is an example-level experiment and has no separate execution path in the verified kernel.

Read columns two and three as assets paid and shares burned. For the two probes they are (6,2) and (3,1). For the two actual exits they are (6,2) and (4,1). With the exits reversed the receipts would be (3,1) and (7,2). A stale probe cannot be treated as a guaranteed payout after an arbitrary account change.

The [reference experiment](../tests/entitlements.py) divides an initial issuance among eight slots using transfers, then donates surplus assets. It runs forward and reverse exit orders from the same allocation. Every refusal is checked against the unchanged input. All successful and rejected calls use synthetic assets.
