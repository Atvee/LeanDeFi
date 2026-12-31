# Architecture and decision log

## One source for each layer

The mathematical layer defines natural-number storage bounds, exact rational prices and legal transitions. The Rust layer implements values and pure functions. Cargo builds the ledger as an ordinary dependency of the protocol crates. Charon extracts that same crate. Aeneas produces the Lean functions imported by the refinement theorems.

Tests exercise the public Rust interfaces. A separate Python oracle uses arbitrary-precision integers and fractions. The only blockchain interface in scope is the accounting boundary. A caller would supply authorized transfers and commit state only on success. No external adapters ship in this version.

| Layer | Source | Review question |
|---|---|---|
| Mathematical semantics | verification/LeanDeFi/Specifications, Arithmetic and AMM/Model | Are units, rounding and the valid domain correct? |
| Executable arithmetic | crates/ledger, crates/leandefi-math | Are failures observable and intermediates representable? |
| Protocol policy | crates/leandefi-amm, crates/leandefi-vault | Which inputs and external promises does the caller supply? |
| Refinement | verification/LeanDeFi/Refinement, AMM and Vault | Does the theorem refer to a generated symbol? |
| Validation | tests, scripts and GitHub Actions | Can another machine reproduce the evidence? |

## Decisions

**01 · Use two Rust channels.** Library tests use Rust 1.85.1. Charon requires its pinned nightly compiler. The check applies to the extracted semantics. Equal behavior across compiler versions is an explicit trust assumption. There are no external Rust dependencies, conditional features, native extensions or build scripts.

**02 · Use unsigned counts.** A u64 token amount supports a proof based on natural-number equality. Products of two u64 values fit u128. A single integer division follows widening. Reserves and aggregate shares use the full u64 range. Even if the final quote fits, the unreduced numerator can exceed a register. The same widened routine prices swaps, fixed-point operations and rates. Never rescale whole-token inputs silently.

**03 · Keep the extraction target small.** The ledger uses scalars, tuples, enums and checked operations. The extracted exact-input policy has no heap, loops or mutable aliases. Direction selection and the decision to commit remain in the caller. This reduces dependencies on standard-library models and makes the proof boundary visible.

**04 · Compute before committing.** Small states implement Copy. The receiver is passed by value, so failure cannot leave a caller with one updated field. A successful fill is only a proposal until the caller retains its new state. Rust ownership prevents many memory mistakes but cannot choose the right financial rounding rule.

**05 · Count aggregate shares.** Minting requests an exact number of LP shares. Requiring ceiling contributions avoids donation of a silently unmatched leg. Authorization, participant balances and custody belong to a separate ledger. One share remains locked. Initial supply is measured relative to X.

**06 · Keep evidence reviewable.** Generated source is compared with a checked-in snapshot. Proof imports always point to fresh translation output. The registry partitions tests, mathematical facts and implementation refinement. The MIT license applies to original work. The external toolchains retain their own licenses.

**07 · Specify the error as part of the result.** An arithmetic rejection must distinguish a zero divisor, overflow and a rate beyond the stated base. The Lean relation requires normal completion of the generated program in all cases. A manual cast follows a comparison in the larger type, so a high bit cannot disappear before the guard. The original public math interface re-exports the extracted definitions.

**08 · Select extraction roots explicitly.** Extracting the entire crate after adding enums pulled in compiler-generated formatting methods with missing definitions. Charon now starts at each public free function and follows its dependencies, including the private rounding and fill helpers. A missing root, stub or changed snapshot fails the check. This relies on the ledger convention that all entry points are plain `pub fn` declarations starting in column one. New modules, methods or macros require updating the inventory and extraction driver.

**09 · Retire the 32-bit pool cap.** The earlier price path rejected a wide numerator before division. The new proof derives representability from the strict output bound. The only additional reserve space needed is for the gross input. The simulation prints products in u128. Rejecting a fill never needs rollback because no partial state is exposed.

**10 · Separate price from settlement.** The exact-output path first computes the least gross amount and compares it with the bidder's maximum. The pool then proposes a forward swap and reduces the payout to the requested amount. A price alone says nothing about available space in the input reserve. The public API and its tests keep this distinction visible.
