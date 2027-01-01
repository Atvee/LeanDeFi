# Research roadmap

## Reproduced scope

The ledger covers signed and decimal conversions, widened arithmetic, paired balance changes and full-width settlement for both order types and directions. [The matrix](research/verification-matrix.md) distinguishes generated contracts from related model lemmas. The [public pool study](research/liquidity-refinement.md) connects the full Rust pool surface, including mint and burn admission, to a supply-adjusted product invariant across mixed executions. The [vault study](research/vault-refinement.md) covers dispatch, conversion, residual totals and histories of generated changes.

The [ownership study](research/ownership-results.md) adds indexed balances, the permanent LP lock, vault donations and finite-history proofs. The owned API composes the aggregate operations with guarded personal debits. It leaves authentication and external payments to the caller.

## Next experiments

1. Extend the indexed books with explicit holder-to-holder share transfers. Specify self-transfer and rejection rules first. Prove that all unrelated balances, protocol fields and total supply remain unchanged. The existing two-register transfer theorem is a starting point.
2. Derive a per-share backing bound for a nonempty vault across mixed actions and donations. Isolate full exits and fresh initialization, where the exchange rate is reset.
3. Run the replication protocol on Apple Silicon and a fixed Linux worker. Collect developer time, change size and repeated timings before comparing costs. Review claims independently before an open-source release tag.

## Deferred

A lending model needs explicit price freshness, interest, collateral and available liquidation liquidity assumptions. A later perpetuals model would separate signed PnL, funding and collateral settlement. Both remain future work. No deployment, live trading or chain integration is required for the accounting study.
