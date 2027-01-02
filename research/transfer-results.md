# Can transferring a claim change how much backs each share?

[Measured revision e827ef0](https://github.com/Atvee/LeanDeFi/commit/e827ef08746eb99228b3898b9c7b11251a246a99) passed [both CI jobs](https://github.com/Atvee/LeanDeFi/actions/runs/53265084033) on 2 January 2027. The [record](evidence/e827ef0.json) includes every project theorem's reported axiom set, test names, reference summaries, controls and timing samples. The [protocol](transfer-protocol.md) specifies the questions and admission policy. The [prior study](ownership-results.md) covered minting and burning claims in indexed books.

## Main result

A successful share transfer changes only ownership. The pool or vault state is identical before and after the call. Every finite owned pool history still reconciles circulating shares with supply minus the locked unit. The original fee and normalized reserve product guarantees carry over. The corresponding vault history reconciles every outstanding share even across full exits and fresh initializations.

A separate result compares vault backing only on intervals of strictly positive supply. It covers deposits, mints, withdrawals, redemptions, donations, share transfers and retained refusals. From a reconciled valid start, the final assets per share are at least the starting assets per share. This compares two aggregate rates. It gives no lower bound on the value received by a particular account, and it assumes synthetic transfers execute as recorded.

## What the proof requires

1. [The generic result contract](../verification/LeanDeFi/Refinement/ShareTransfer.lean) follows the destination guard and both postings in the translated Rust code. A successful debit determines the exact array supplied to the credit. The return relation also fixes the typed errors. For any book that reconciles with a u64 supply, `reconciled_transfer_iff` characterizes success by a valid destination and an existing, funded source. No extra capacity premise is required.
2. [The balance proof](../verification/LeanDeFi/Invariants/ShareTransfer.lean) fixes each account individually. A transfer to the same slot cancels exactly. On two distinct slots the sender loses and the recipient gains the same amount. The total after the debit bounds the destination balance. This proves why a checked addition can never fail for a reconciled book with a funded sender and a valid recipient.
3. [The generated vault bound](../verification/LeanDeFi/Vault/Backing.lean) expresses the difference between two cross products. The [mathematical model](../docs/mathematical-model.md#backing-across-nonempty-intervals) derives all four strict rounding bounds. The [history theorem](../verification/LeanDeFi/Vault/Live.lean) needs positivity to cancel an intermediate supply. The guard for every successor is part of the path relation.
4. Consider 3 shares backed by 10 assets after a donation. Move all shares to a second account and redeem them. Both totals become zero. A new deposit of one asset creates one share. The endpoint rate has fallen from 10/3 to 1, although each adjacent cross-product check succeeds. The Rust regression executes the calls. Lean separately checks the arithmetic counterexample to unrestricted cancellation.

## What distinguishes two implementations?

Start from the [regression](../crates/ledger/tests/share_transfers.rs) with balances (0,99,0,20) and one locked share. Move 60 shares from slot 1 to slot 2.

| Observation | Intended credit | Credit sent back to sender |
|---|---|---|
| Balances | (0,39,60,20) | (0,99,0,20) |
| Circulating supply | 119 | 119 |
| Aggregate supply | 120 | 120 |
| Aggregate protocol state | Unchanged | Unchanged |

In the disposable Rust copy the redirected credit failed the targeted account regression. The changed translation elaborated successfully. The original `transfer_shares_refines` proof then failed in the designated theorem. The supply invariant alone cannot distinguish the outcomes. The test distinguishes them on this fixture, and the original contract fixes all successful endpoint effects for arbitrary model inputs. One control does not estimate a population detection rate.

## Evidence and reproducibility

| Measure | Indexed ownership | With transfers |
|---|---:|---:|
| Public operations under contract after classification | 39 of 39 | 40 of 40 |
| Audited project theorems including helpers | 145 | 162 |
| Rust tests | 30 | 34 |
| Matched comparisons and history rows | 60,303 | 64,411 |
| Targeted Rust variations rejected | 8 | 9 |
| Retranslated variations rejected in the intended proof | 7 | 8 |

The [account oracle](../tests/ownership.py) keeps the original 8,201 requests and starts a fresh pair of books for 12 directed requests and 4,096 pseudorandom requests from seed 20270102. It computes simultaneous signed account changes independently of the two sequential postings. The comparator checks the receipt, every aggregate field and all sixteen balances on each row. The new series includes 579 accepted pool transfers and 568 accepted vault transfers, including zero and self-transfers. Across both histories, 12,283 rows had positive supply at both ends and 2,321 accepted conversions started with positive supply. These checks are subsets of the matched rows. A full exit contributes a residual check but no rate comparison.

Use the [pinned environment](../docs/verification-guide.md) and run `make setup`, `make check`, `make variations`, `make proof-variation` and `make benchmark`. From the reporting revision, recount the two archives with `python3 scripts/observations.py research/evidence/29c8c4a.json research/evidence/e827ef0.json`. The first archive preceded the promotion of eight owner contracts. Their later classification is reflected in the comparison table.

## Change size and timings

The [comparison with the prior main branch](https://github.com/Atvee/LeanDeFi/compare/de3edd4e289858e5d3345de29ac272dcfa2121fb...e827ef08746eb99228b3898b9c7b11251a246a99) spans 29 files before the reporting commit. The table counts additions and deletions separately. The seven authored Lean files include imports, specifications and comments. Moving a helper between files counts in both directions.

| Source group | Added lines | Deleted lines |
|---|---:|---:|
| Build and reporting scripts | 134 | 1 |
| Documentation and registry | 118 | 15 |
| Tests and replay | 145 | 4 |
| Rust implementation | 24 | 0 |
| Lean specifications, proofs and imports | 416 | 15 |
| Extraction snapshot | 21 | 0 |

Line counts describe the size of this change. Several lemmas apply to existing vault actions, so dividing all added Lean lines by the new Rust lines would misrepresent proof cost.

The Rust job ran on Ubuntu 24.04 x86-64 with AMD EPYC 7763 64-Core Processor, 4 logical CPUs and 15 GiB of memory reported by the runner. The build and tests took 4.703 s. On a separate Ubuntu runner with a restored dependency cache, `make check` took 72.935 s after setup. Lean checked 40 modules in 48.584 s. The negative controls ran separately.

The Rust timing loop used one discarded warm-up and 21 fresh release processes, each performing one million floor multiply-divides. The median was 4,416,303 ns per loop, with an interquartile range of 21,710 ns and a nearest-rank 95th percentile of 4,446,159 ns. The [sampling protocol](methodology.md) excludes startup. This is a shared-host observation. No Mac measurement, fixed-host comparison, developer time or production throughput estimate is available.
