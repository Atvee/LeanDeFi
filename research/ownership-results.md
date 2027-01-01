# Can total supply identify the right owner?

[Measured revision 29c8c4a](https://github.com/Atvee/LeanDeFi/commit/29c8c4a563a1baff8911fbccb3396aaebbf5ca37) passed [both CI jobs](https://github.com/Atvee/LeanDeFi/actions/runs/53160138158) on 1 January 2027. The [machine-readable observations](evidence/29c8c4a.json) include the per-theorem axiom sets, targeted variations, seeds, outcomes and runner measurements. See the [acceptance criteria](ownership-protocol.md) and the preceding [aggregate vault study](vault-refinement.md).

## Two changes with different evidence

Consider an initial pool with reserves (30,60), LP supply 30 and founder in slot 2. Its balances are (0,0,29) plus one locked unit. Minting five shares costs five X and ten Y. Both of the following outcomes reconcile with the new supply.

| Credited account | Balances | Reserves | Supply including lock |
|---|---|---|---:|
| Requested slot 1 | (0,5,29) | (35,70) | 35 |
| Redirected to slot 0 | (5,0,29) | (35,70) | 35 |

The wrong recipient is undetectable by the reserve product, total supply, or any predicate using only these aggregate fields. The [Rust regression](../crates/ledger/tests/positions.rs) first compares those fields and then distinguishes the arrays. A disposable source change forcing the recipient to zero failed this regression. Its newly translated module elaborated, but the original `provide_refines` proof failed. This experiment tests whether the proof depends on the actual owner argument.

A second variation leaves the supply debit in place while charging the owner zero shares. It failed the targeted owner debit regression and the `post_refines` proof. In contrast to the recipient control, this change can also break reconciliation. These are selected diagnostic examples. They cannot establish a population detection rate or an advantage in authoring time.

## From a word update to histories

[The result contract](../verification/LeanDeFi/Refinement/Ownership.lean) relates the generated array read and write to a replacement in a list of natural numbers. [The mathematical lemma](../verification/LeanDeFi/Invariants/Ownership.lean) fixes the selected entry, every other entry and the sum difference. The wrapper proofs compare each public return with its underlying aggregate operation and the posting. For a vault withdrawal, the debit uses the actual rounded shares. For a swap, the entire account array stays fixed.

The [history theorems](../verification/LeanDeFi/Invariants/Books.lean) are inductive. For any finite generated history from a valid, reconciled initial book they preserve reconciliation. The pool includes the locked unit and inherits its normalized product bound. The vault includes explicit donations, full exits and re-entry. The proof treats retention of the old state on a refusal as caller policy. It does not recover an identity from an index or model external token execution.

## Measured results

| Observation | Aggregate vault study | This run |
|---|---:|---:|
| Public Rust operations with result contracts after classification | 31 of 31 | 39 of 39 |
| Audited project theorems, including helpers | 113 | 145 |
| Rust tests | 25 | 30 |
| Comparisons and replay steps | 52,102 | 60,303 |
| Targeted Rust control failures | 6 | 8 |
| Retranslated control failures in designated proofs | 5 | 7 |

The measured run kept the eight new functions at implemented status until the proofs and controls passed. The [updated registry](registry.json) records all eight contracts. Counts include snapshot readers and wrappers, exclude private helpers, and say nothing about unmodeled properties.

The [new replay](../tests/ownership.py) starts with nine directed operations followed by 8,192 requests from seed 20270101. For each row, the reference uses exact arithmetic for the aggregate proposal and computes the personal credit or debit from the difference of the two supplies. The comparator checks the receipt, both aggregate snapshots and all sixteen balances after each request. There were 95 personal-balance refusals, 654 unknown index refusals and 799 accepted donations. Unknown indices are checked only after a successful aggregate proposal. Repeated rows are counted separately.

## Reproduction and cost

Use the [pinned environment](../docs/verification-guide.md) on the measured revision. The Rust job timed `make build test` at 0m3.573s. On a separate Ubuntu runner `make check` took 1m5.102s after setup. The Lean module timer reported 35 modules in 41.921 s. The negative controls ran separately. These single observations do not establish performance on Apple Silicon, production throughput or proof development effort.
