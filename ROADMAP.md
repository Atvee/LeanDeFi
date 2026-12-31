# Research roadmap

## Reproduced scope

The ledger extraction establishes checked arithmetic, atomic transfer and paired issuance contracts. Integer pricing and reserve updates have a conditional kernel proof. The Rust AMM and vault expose working synthetic simulations and tests. [Verification status](research/verification-matrix.md) distinguishes public wrapper coverage from individual proof obligations.

## Next experiments

1. Translate the widened multiply-divide and checked narrowing path. Prove the result and every error branch together. Evaluate the proof cost of u128 casts before removing the pool cap.
2. Extend generated execution through the fee calculation and both slippage guards. Quantify over the exact-output inversion. Add a separate history invariant that accounts for LP deposits and withdrawals through explicit external flows.
3. Connect deposit, mint, withdrawal and redemption dispatch to their conversion theorems. Add per-account share ownership, then model donations as explicit actions.
4. Run the replication protocol on Apple Silicon and a fixed Linux worker. Collect developer time, change size and repeated timings before comparing costs. Review claims independently before an open-source release tag.

## Deferred

A lending model needs explicit price freshness, interest, collateral and available liquidation liquidity assumptions. A later perpetuals model would separate signed PnL, funding and collateral settlement. Both remain future work. No deployment, live trading or chain integration is required for the accounting study.
