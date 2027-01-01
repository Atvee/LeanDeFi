# Research roadmap

## Reproduced scope

The ledger covers signed and decimal conversions, widened arithmetic, paired balance changes and full-width settlement for both order types and directions. [The matrix](research/verification-matrix.md) distinguishes generated contracts from related model lemmas. The [public pool study](research/liquidity-refinement.md) connects the full Rust pool surface, including mint and burn admission, to a supply-adjusted product invariant across mixed executions. The [vault study](research/vault-refinement.md) covers dispatch, conversion, residual totals and histories of generated changes.

## Next experiments

1. Add per-account share ownership and prove the sum of balances equals circulating supply. Include the permanent locked unit in the pool reconciliation. Then model donations as explicit actions.
2. Run the replication protocol on Apple Silicon and a fixed Linux worker. Collect developer time, change size and repeated timings before comparing costs. Review claims independently before an open-source release tag.

## Deferred

A lending model needs explicit price freshness, interest, collateral and available liquidation liquidity assumptions. A later perpetuals model would separate signed PnL, funding and collateral settlement. Both remain future work. No deployment, live trading or chain integration is required for the accounting study.
