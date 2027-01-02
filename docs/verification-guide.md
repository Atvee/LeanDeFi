# Reproducing the proof chain

## Environment

Use rustup, Python 3.11 or later, GNU Make, Git, curl, tar and [elan](https://github.com/leanprover/elan). Place rustup and elan proxies on PATH. The scripts support Linux x86-64, Linux AArch64 and macOS Apple Silicon release archives. CI evidence currently covers Ubuntu 24.04 x86-64 only.

| Role | Pin |
|---|---|
| Cargo tests | Rust 1.85.1 |
| Extraction | nightly-2026-11-25 with rustc-dev, llvm-tools, rust-src and Miri |
| Charon | bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9 |
| Aeneas | f06cd91e15348b9f52dd41a932ba96f5c3cfbb95 |
| Lean | leanprover/lean4:v4.38.0-rc2 |
| Mathlib | 3b556f815b813d7d43e156c4ffc2c07abb413ce0 |

The matched release includes Charon and Aeneas along with the Lean backend. The installer checks the archive SHA-256 before unpacking and checks the backend Lean version, extractor compiler and dependency revisions. Reused local tool directories are trusted. The stored digest marker is not an integrity check of every expanded file.

## Clean reproduction

Run from the repository root.

```bash
make setup
make check
make simulate
make variations
make proof-variation
make benchmark
```

Setup extracts the ledger before asking the Mathlib cache for the transitive imports of Aeneas and LeanDeFi. A network connection is necessary for installation. Examples use only synthetic values. Cargo itself needs no third-party crates. For an ordinary Rust-only loop run `make build test`.

The extraction command template from the ledger crate is `charon cargo --preset=aeneas --sysroot=default --start-from=crate::<function> … --start-from=crate::pool --start-from=crate::vault --start-from=crate::positions --dest-file=… -- --lib --locked`. The next step is `aeneas -backend lean … -dest … -namespace Ledger`. See [the driver](../scripts/translate.py) for path resolution and both invocations. The source directory is the same Cargo dependency the AMM uses. Charon uses its own matched nightly.

The extractor runs twice in fresh directories, compares output bytes and compares the result with the snapshot after trimming trailing whitespace. Each free function at the ledger crate root has its own start argument. Two module roots bring in the inherent methods. The positions root brings in the generic wrappers and their private posting operation. The driver checks every public method against its generated namespace, `Ledger.pool.Pool` or `Ledger.vault.Vault`. All selected definitions must appear in the emitted code. Opaque declarations and placeholders fail the check. It writes the generated module under verification/LeanDeFi/Generated. CI retains the LLBC, generated source and audit output for 14 days. The snapshot is for review only.

After setup, use `make verify` to repeat translation and proofs. For conventional Lake builds use `cd verification && lake build`. The faster script checks modules in dependency order using the same Lean compiler under Lake, with release backend artifacts. A missing Aeneas build triggers a source build. Use `make audit` after compilation to report theorem dependencies. The checker rejects project placeholders, scans generated definitions and allows only propext, Classical.choice and Quot.sound in the reported transitive axiom sets. This check complements review of the statement and named assumptions.

## Reading one result

Start with [the ledger contract](../verification/LeanDeFi/Specifications/Ledger.lean). Then compare the [Rust kernel](../crates/ledger/src/lib.rs), [snapshot](../verification/snapshots/Ledger.lean) and [refinement](../verification/LeanDeFi/Refinement/Ledger.lean).

For debit, a financial refusal is `ok none`. The outer result records that execution completed. A successful debit produces `ok (some z)` with a precise natural value. The proof cases on the checked primitive and uses the scalar library lemma to recover either the rejected inequality or the exact stored difference. Matching the option after projecting each register to its value proves both directions together.

The transfer proof combines two such witnesses. A transition selects the returned pair or the old pair on rejection. Induction makes the number of requests arbitrary. The [wide arithmetic proof](../verification/LeanDeFi/Refinement/Wide.lean) extends this pattern to typed errors. `Delivers` maps an exact value to a concrete register with the same natural value and each error to its own `ok (.Err …)` branch. Widening both operands gives an exact product. Division and remainder agree on their rejection domain. The proof then splits on rounding direction and tests representability after the increment.

The [exact-input proof](../verification/LeanDeFi/AMM/Input.lean) uses `Responds` to require an actual receipt even for a rejection. It identifies the result of the basis-point operation with the ideal effective input. It then uses the generated reserve update and the two debit results to recover the actual output and fee. The [history bridge](../verification/LeanDeFi/AMM/History.lean) turns every such execution into a legal step. The rejection cases retain both original balances.

The [public method proofs](../verification/LeanDeFi/AMM/Pool.lean) relate individual fields to the settlement specification. [LPRefinement](../verification/LeanDeFi/AMM/LPRefinement.lean) checks both liquidity methods against [the admission rules](../verification/LeanDeFi/Specifications/LP.lean). In [PoolHistory](../verification/LeanDeFi/AMM/PoolHistory.lean), inspect `lp_returned` first. An equality of generated results forces the abstract amount witnesses to coincide with the caller's returned words. The subsequent proofs reuse the resulting equalities to construct each event. The last theorem inducts over the reflexive transitive closure of the public step relation.

## Audit a share update

Compare [postSpec](../verification/LeanDeFi/Specifications/Ownership.lean) with [post_refines](../verification/LeanDeFi/Refinement/Ownership.lean). The Lean term `Slots N` is an Aeneas array of u64 words. The function `claims` projects each word to its natural value. The bound on the index establishes that both array operations return normally. A return of UnknownOwner is an expected financial decision. An out-of-bounds failure in the outer semantics would violate the contract.

[The wrapper statements](../verification/LeanDeFi/Refinement/Books.lean) exhibit concrete returns from the aggregate operations and specify how each is combined with a posting. Their use of an existing generated operation is intentional. Read them together with the aggregate contracts that determine amounts and errors. Follow [`placed_success`](../verification/LeanDeFi/Refinement/ShareTransfer.lean) into [`transact_balanced`](../verification/LeanDeFi/Invariants/Books.lean) to see why a withdrawal charges the returned share quantity, even when the input is denominated in assets.

The transfer result is nested. The outer `ok` describes normal execution, the inner return describes a committed book or a typed refusal. Compare [the extracted guard](../verification/snapshots/Ledger.lean) with [the list specification](../verification/LeanDeFi/Specifications/ShareTransfer.lean). In the success branch the first `post_refines` produces a concrete intermediate array. Rewriting its list projection allows `package_post` to prove the second call reads the debited book. This dependency is what the redirected-credit experiment tests.

## Failure triage

- Missing generated import means extraction did not complete. Run `make translate` and inspect the first error.
- A changed snapshot requires checking the Rust diff, generated definitions and pins. Refresh it only from reviewed extractor output.
- A dependency revision mismatch requires a coordinated update of versions, the backend and both lock files. Avoid an unconstrained Lake update.
- A failed theorem check invalidates its status for that revision. Publish evidence only from a green run. Locally generated evidence may come from a previous revision. Reproduce from a clean checkout before citing it.

## Reproduce the negative controls

After `make check`, run `make proof-variation`. The driver separately changes debit, ceiling increment, reverse-side receipt fields, the X mint limit, vault mint rounding, the personal debit, the recipient of an LP mint, the recipient of a share transfer and the denomination of a full redemption in disposable copies. It checks each change reaches the generated code and that this code compiles. It recursively recompiles affected imports against the changed translation. Only the intended contract may fail. Logs are in `evidence/proof-variation.txt`, `evidence/proof-ceiling.txt`, `evidence/proof-orientation.txt`, `evidence/proof-mint-limit.txt`, `evidence/proof-vault-mint.txt`, `evidence/proof-owner-burn.txt`, `evidence/proof-recipient.txt`, `evidence/proof-transfer.txt` and `evidence/proof-redemption.txt`.

## Follow a full holder exit

Start at [the Rust wrapper](../crates/ledger/src/positions.rs) and compare the matching definition in the [translation snapshot](../verification/snapshots/Ledger.lean). The [refinement](../verification/LeanDeFi/Refinement/Redemption.lean) links the guarded array read to an existing redemption call. The proof uses the actual word returned by that read. A full exit redeems shares. Replacing it by a withdrawal spends a quantity of assets with different units. A unit-price example can make both actions look identical. The targeted regression uses a vault with ten assets and three shares.

For machine measurements, use the [host replication protocol](../research/methodology.md#host-replication). The ordinary check and the extended replication store separate stage reports under the ignored evidence directory.
