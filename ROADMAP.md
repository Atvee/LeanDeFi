# Research roadmap

## Reproduced scope

The ledger covers signed and decimal conversions, widened arithmetic, paired balance changes and full-width settlement for both order types and directions. [The matrix](research/verification-matrix.md) distinguishes generated contracts from related model lemmas. The [public pool study](research/liquidity-refinement.md) connects the full Rust pool surface, including mint and burn admission, to a supply-adjusted product invariant across mixed executions. The [vault study](research/vault-refinement.md) covers dispatch, conversion, residual totals and histories of generated changes.

The [ownership study](research/ownership-results.md) adds indexed balances, the permanent LP lock, vault donations and finite-history proofs. The owned API composes the aggregate operations with guarded personal debits. It leaves authentication and external payments to the caller.

The [transfer and backing study](research/transfer-results.md) connects holder-to-holder transfers to exact balance equations and extends reconciliation through those calls. The vault results give a strict one-step rounding bound and compare rates through finite intervals with positive supply. A complete exit and re-entry demonstrates why the interval stops at zero.

The [holder redemption study](research/entitlement-results.md) relates a full exit to its exact floor claim. It bounds the simultaneous quote shortfall, proves that reachable positive holdings have a positive payout and establishes conservation through sequential exits. Order sensitivity is measured on paired portfolios.

## Release work remaining

1. Repeat [the host protocol](research/methodology.md#host-replication) with `make replicate` on Apple Silicon and a fixed Linux worker. Compare cold and warm stages using matching revisions and thread limits. Record machine configuration, workload isolation, memory units and human effort separately. The shared Linux run provides a baseline.
2. Obtain an independent reproduction from a clean checkout. Check the statement of every public result contract against its Rust signature and reviewed generated body. In particular examine treatment of empty supply, units, error order, payment assumptions and the trace completion hypothesis. Resolve any discrepancies before a release tag.

## Deferred

A lending model needs explicit price freshness, interest, collateral and available liquidation liquidity assumptions. A later perpetuals model would separate signed PnL, funding and collateral settlement. Both remain future work. No deployment, live trading or chain integration is required for the accounting study.
