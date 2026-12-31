# Research roadmap

## Reproduced scope

The ledger now covers checked arithmetic, widened multiply-divide, paired balance changes, full-width swap pricing, exact-input receipts and inverse prices. [The matrix](research/verification-matrix.md) lists the domain of each contract. The aggregate vault and liquidity wrappers also run locally with synthetic assets.

## Next experiments

1. Extend the conversion proofs to signed inputs and decimal scaling. Compare a checked exponentiation model with a finite table of scale factors.
2. Verify exact-output settlement, including retained surplus and orientation. Add a liquidity history invariant with explicit external asset flows.
3. Connect deposit, mint, withdrawal and redemption dispatch to their conversion theorems. Add per-account share ownership, then model donations as explicit actions.
4. Run the replication protocol on Apple Silicon and a fixed Linux worker. Collect developer time, change size and repeated timings before comparing costs. Review claims independently before an open-source release tag.

## Deferred

A lending model needs explicit price freshness, interest, collateral and available liquidation liquidity assumptions. A later perpetuals model would separate signed PnL, funding and collateral settlement. Both remain future work. No deployment, live trading or chain integration is required for the accounting study.
