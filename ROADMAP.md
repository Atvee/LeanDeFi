# Research roadmap

## Reproduced scope

The ledger covers signed and decimal conversions, widened arithmetic, paired balance changes and full-width settlement for both order types and directions. [The matrix](research/verification-matrix.md) distinguishes generated contracts from related model lemmas. The [public pool study](research/liquidity-refinement.md) connects the full Rust pool surface, including mint and burn admission, to a supply-adjusted product invariant across mixed executions. The [vault study](research/vault-refinement.md) covers dispatch, conversion, residual totals and histories of generated changes.

The [ownership study](research/ownership-results.md) adds indexed balances, the permanent LP lock, vault donations and finite-history proofs. The owned API composes the aggregate operations with guarded personal debits. It leaves authentication and external payments to the caller.

The [transfer and backing study](research/transfer-results.md) connects holder-to-holder transfers to exact balance equations and extends reconciliation through those calls. The vault results give a strict one-step rounding bound and compare rates through finite intervals with positive supply. A complete exit and re-entry demonstrates why the interval stops at zero.

## Next experiments

1. Repeat the [measurement protocol](research/methodology.md) on Apple Silicon and a fixed Linux worker. Record cache state, setup, peak memory and developer time separately. The shared runner samples are a baseline for the procedure.
2. Relate a holder's actual redeemable asset amount to the ideal fraction of vault assets at each step. Separate changes due to rounding from changes due to a transfer or an explicit donation. Characterize any refusal near a full exit.
3. Have another reviewer reproduce the reported results from a clean checkout and examine the statement of each public contract before a release tag.

## Deferred

A lending model needs explicit price freshness, interest, collateral and available liquidation liquidity assumptions. A later perpetuals model would separate signed PnL, funding and collateral settlement. Both remain future work. No deployment, live trading or chain integration is required for the accounting study.
