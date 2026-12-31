# Research roadmap

## Reproduced scope

The ledger covers signed and decimal conversions, widened arithmetic, paired balance changes and full-width settlement for both order types and directions. [The matrix](research/verification-matrix.md) distinguishes generated contracts from related model lemmas. The liquidity model accounts for explicit flows and uses a supply-adjusted product across mixed histories.

## Next experiments

1. Translate liquidity mint and burn admission, balance changes and supply updates. Prove that each successful Rust change constructs a modeled liquidity event. Cover dust and spending limits on refusal.
2. Close the gap between public Pool methods and the ledger. Check that request construction, error conversion and share metadata survive the adapter.
3. Connect deposit, mint, withdrawal and redemption dispatch to their conversion theorems. Add per-account share ownership, then model donations as explicit actions.
4. Run the replication protocol on Apple Silicon and a fixed Linux worker. Collect developer time, change size and repeated timings before comparing costs. Review claims independently before an open-source release tag.

## Deferred

A lending model needs explicit price freshness, interest, collateral and available liquidation liquidity assumptions. A later perpetuals model would separate signed PnL, funding and collateral settlement. Both remain future work. No deployment, live trading or chain integration is required for the accounting study.
