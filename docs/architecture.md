# Architecture and decision log

## One source for each layer

The mathematical layer defines natural-number storage bounds, exact rational prices and legal transitions. The Rust layer implements values and pure functions. Cargo builds the ledger as an ordinary dependency of the protocol crates. Charon extracts that same crate. Aeneas produces the Lean functions imported by the refinement theorems.

Tests exercise the public Rust interfaces. A separate Python oracle uses arbitrary-precision integers and fractions. The only blockchain interface in scope is the accounting boundary. A caller would supply authorized transfers and commit state only on success. No external adapters ship in this version.

| Layer | Source | Review question |
|---|---|---|
| Mathematical semantics | verification/LeanDeFi/Specifications, Arithmetic and AMM/Model | Are units, rounding and the valid domain correct? |
| Executable arithmetic | crates/ledger, crates/leandefi-math | Are failures observable and intermediates representable? |
| Protocol policy | crates/ledger/src/pool.rs, crates/ledger/src/vault.rs and their public re-exports | Which inputs and external promises does the caller supply? |
| Refinement | verification/LeanDeFi/Refinement, AMM and Vault | Does the theorem refer to a generated symbol? |
| Validation | tests, scripts and GitHub Actions | Can another machine reproduce the evidence? |

## Decisions

**01 · Use two Rust channels.** Library tests use Rust 1.85.1. Charon requires its pinned nightly compiler. The check applies to the extracted semantics. Equal behavior across compiler versions is an explicit trust assumption. There are no external Rust dependencies, conditional features, native extensions or build scripts.

**02 · Use unsigned counts.** A u64 token amount supports a proof based on natural-number equality. Products of two u64 values fit u128. A single integer division follows widening. Reserves and aggregate shares use the full u64 range. Even if the final quote fits, the unreduced numerator can exceed a register. The same widened routine prices swaps, fixed-point operations and rates. Never rescale whole-token inputs silently.

**03 · Keep the extraction target small.** The ledger uses scalars, tuples, enums and checked operations. The extracted exact-input policy has no heap, loops or mutable aliases. The caller supplies a side and decides whether to commit. The generated code handles reserve orientation. This reduces dependencies on standard-library models and makes the proof boundary visible.

**04 · Compute before committing.** Small states implement Copy. The receiver is passed by value, so failure cannot leave a caller with one updated field. A successful fill is only a proposal until the caller retains its new state. Rust ownership prevents many memory mistakes but cannot choose the right financial rounding rule.

**05 · Count aggregate shares.** Minting requests an exact number of LP shares. Requiring ceiling contributions avoids donation of a silently unmatched leg. The optional positions module reconciles individual balances. Authorization and custody remain external. One share remains locked. Initial supply is measured relative to X.

**06 · Keep evidence reviewable.** Generated source is compared with a checked-in snapshot. Proof imports always point to fresh translation output. The registry partitions tests, mathematical facts and implementation refinement. The MIT license applies to original work. The external toolchains retain their own licenses.

**07 · Specify the error as part of the result.** An arithmetic rejection must distinguish a zero divisor, overflow and a rate beyond the stated base. The Lean relation requires normal completion of the generated program in all cases. A manual cast follows a comparison in the larger type, so a high bit cannot disappear before the guard. The original public math interface re-exports the extracted definitions.

**08 · Select extraction roots explicitly.** Extracting the entire crate after adding enums pulled in compiler-generated formatting methods with missing definitions. Charon now starts at each public free function and follows its dependencies, including the private rounding and fill helpers. A missing root, stub or changed snapshot fails the check. Free functions use plain `pub fn` declarations starting in column one. Each protocol has its own module root. Additional modules, methods or macros require reviewing the inventory and extraction driver.

**09 · Retire the 32-bit pool cap.** The earlier price path rejected a wide numerator before division. The new proof derives representability from the strict output bound. The only additional reserve space needed is for the gross input. The simulation prints products in u128. Rejecting a fill never needs rollback because no partial state is exposed.

**10 · Separate price from settlement.** The exact-output path first computes the least gross amount and compares it with the bidder's maximum. The ledger checks capacity and debits the exact request. The price theorem justifies omitting a second forward execution. A price alone says nothing about available space in the input reserve. The public API and its tests keep this distinction visible.

**11 · Bound scales before lookup.** A u64 stores powers of ten through exponent 19. The Rust lookup has twenty branches, checked by Lean against natural exponentiation. Validation happens before lookup, so the default branch is only reachable for 19. Compared with computing a power of the absolute exponent difference, the two lookups allow one direct specification for both directions. This trades a small table and a wider intermediate for a single proof path. The Rust regression compares the table with checked exponentiation at all 256 decimal counts. No speed comparison was made.

**12 · Settle orders in original reserve order.** The pool methods assemble a typed request, then delegate to the ledger. When Y is the input, the ledger reverses the two balances before pricing and restores X and Y on return. Gross, payout and fee stay in trade order. The shared result carries all five quantities, so a caller need not infer a transfer from reserve differences. The public pool methods copy supply and fee metadata into the new snapshot. The public method contracts also require this metadata to be exact.

**13 · Normalize the liquidity invariant.** A withdrawal changes total supply. Divide the product by squared supply to compare backing across changing share counts. The proof cross-multiplies in naturals and uses the locked share to justify cancellation. The LP model records accepted external flows. A separate simulation proof maps the translated pool operations onto these events. Participant rights remain outside the state.

**14 · Extract the public pool directly.** Rust requires inherent methods to be defined in the same crate as their type. The ledger owns Pool, Fill, PoolError and the implementation in [pool.rs](../crates/ledger/src/pool.rs). The AMM crate re-exports the same items, including the Error alias. This keeps the consumer imports stable and avoids a second implementation of the wrapper. Explicit matches expose the order in which typed errors return. The price of this move is that the ledger now contains protocol-specific code alongside its scalar kernel.

**15 · State the commit rule.** Both layers pass small immutable values. Each history step requires a normal return from one public state-changing method. A success installs the new pool. An error keeps the old pool. A query changes nothing. The history proof assumes that the caller follows this rule and that the starting state is valid. It does not certify a caller that discards an accepted pool, commits stale state or moves a different number of tokens.

**16 · Keep one vault state transition.** The [Rust vault module](../crates/ledger/src/vault.rs) separates pricing, positive-flow checks, balance changes and validation of the remaining totals. The public crate re-exports the original names. Explicit matches on each result make the extracted branches easy to inspect. All conversion paths reuse widened multiplication. Both protocols use the same pair-credit lemma in the arithmetic refinement layer.

**17 · Count public financial operations.** The registry counts nineteen public ledger free functions, seven pool methods, five vault methods and ten ownership functions. A re-export creates no new implementation. Helpers, data types, derived traits, examples and test utilities fall outside this denominator. Symbol checks and a transitive axiom audit support review. Neither establishes that a statement captures all economically relevant behavior.

**18 · Distinguish aggregate quotes from owned executions.** The original pool and vault operate on total reserves and outstanding supply. Keep those public contracts intact. An [owned snapshot](../crates/ledger/src/positions.rs) pairs one such state with an array of individual balances. Calling an aggregate method on a copy from `snapshot` does not mutate or replace the book. The owned operations first obtain an aggregate proposal, then validate and post its actual share change. If either stage refuses, the caller retains the original book. This fixes error precedence even when an invalid index and an invalid financial request coincide.

**19 · Carry the account count in the type.** The const parameter in `Owned<T, N>` fixes the number of slots for that book. A caller cannot accidentally install an eight-slot state in place of a four-slot state. The checked array operations translate to [Aeneas array primitives](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/backends/lean/Aeneas/Std/Array/Array.lean). The proof uses their list view to compare every index. This keeps the kernel allocation-free. Pass-by-value snapshots can involve copies proportional to N. Use small N in local experiments. The design makes no claim about scalable storage or arbitrary layouts that exceed the target's memory.

**20 · Model donations as explicit actions.** A donation changes the price of existing vault shares. It is observable, needs a live vault and creates no ownership entry. A zero donation returns Dust first. A donation into an empty vault returns EmptyVault. A positive inflow exceeding the asset register returns Capacity. There is no corresponding implicit reconciliation against an external token balance.

**21 · Move only the shares.** The generic `transfer_shares` consumes an owned snapshot and reconstructs it with the same protocol state. Its type parameter lets one proof cover LP and vault shares. The caller chooses the book and authenticates the source. The destination guard runs first so that an unknown endpoint takes precedence over insufficient funds. A local Clippy expectation keeps the explicit debit result match visible in the reviewed translation. Successful transfers project to a zero-length aggregate path.

**22 · Compare vault rates only over live intervals.** Total accounting spans arbitrary histories, including full exits. For a per-share comparison the start and every successor must have a positive supply. Two separate relations preserve this distinction. Multiplication and cancellation take place in Lean naturals and exact Python arithmetic, with no additional product calculated in the Rust transition.

**23 · Keep request units in the action.** A holder asks to redeem their entire position. The wrapper checks the slot first because a balance is needed to construct the request. Its value is already a share count. Submitting a withdrawal would reinterpret the same integer as assets. The wrapper reuses the generated redemption path and has no independent pricing code. The proof maps the wrapper to an existing owned step or a retained error, so no additional history constructor is needed.

**24 · Compare claims at a single snapshot before simulating exits.** [The replay](../crates/ledger/examples/ownership.rs) can print a candidate and restore the original book for the next probe. Whole-balance quotes use one common denominator. Sequential exits update the denominator and the assets. A separate trace records cumulative receipts because the ordinary state relation alone does not expose them.

**25 · Isolate resource readings.** Each verification stage runs under a new Python worker. The existing Make targets are still callable individually. A completed report records the requested order and a zero exit status for every stage. Directory presence, wall time and CPU measurements are collected separately. Automated timing cannot establish human proof development effort.
