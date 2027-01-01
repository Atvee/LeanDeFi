# The public pool as a transition system

[Revision 9a775ae](https://github.com/Atvee/LeanDeFi/commit/9a775aebd43a196c726241f9c1a31362d8054fea) passed [both jobs](https://github.com/Atvee/LeanDeFi/actions/runs/53110813711) on 1 January 2027. The [run record](evidence/9a775ae.json) includes the theorem inventory, reported axiom dependencies, test names, machine information, control results and command timings. Compare with the [previous study](conversions-settlement.md).

## Research question

Can a theorem over accepted abstract liquidity events tell us anything about real public calls, including their rejection decisions? The proof needs two distinct results.

1. The [LP contracts](../verification/LeanDeFi/AMM/LPRefinement.lean) identify the full result of each generated call. Deposit assumes a positive supply. Withdrawal uses its own burn guard to establish positivity before dividing. Both include the transferred amounts, new reserves, supply, rate and exact error ordering.
2. The [transition proof](../verification/LeanDeFi/AMM/PoolHistory.lean) realizes a legal model event on every success and a stationary step on every refusal. The model's product inequality therefore holds over public executions. Only the public history fixes the pool rate across steps. A caller must actually use the returned snapshot on success.

A deposit of two shares into reserves (3,7) with supply 3 costs (2,5). Restricting X to two is sufficient. A strict check rejects that request, yet leaves all balances and the normalized product unchanged. The Rust equality regression rejected this change. After fresh translation, the altered module elaborated but the original deposit refinement failed in the expected theorem. A result contract can distinguish missing successes even when a preservation property remains true.

## Observations

| Quantity | Prior study | Public pool study |
|---|---:|---:|
| Audited project theorems | 83 | 99 |
| Public operations with implementation contracts | 19 of 31 | 26 of 31 |
| Rust tests | 22 | 25 |
| Exact numeric and transfer comparisons | 37,175 | 37,175 |
| Individual trade comparisons | 3,600 | 3,600 |
| Successive pool snapshots | 4,096 | 4,096 |
| Additional independent LP requests | — | 3,711 |

The measured revision checked the new theorems while the published inventory still listed 19 contracts. After proof acceptance the registry was updated to count all seven public pool methods. The study counts conditional contracts once per public operation. The denominator includes state readers and excludes private helpers. The new vault comparison also ran 3,520 cases on the preceding vault implementation.

The [LP reference](../tests/limits.py) uses exact signed flows. Rounding toward positive infinity computes the contribution on a mint and the negative of the payout on a burn. It enumerates 42 fresh snapshots and 32 after trades. Of 3,048 mints, 610 succeeded, 148 returned Dust, 1,020 Slippage and 1,270 Capacity. Of 663 burns, 232 succeeded, 163 returned Dust and 268 Insufficient. The corpus deliberately concentrates on boundary conditions. These are observations on selected synthetic rows, with no estimate of real-world frequencies.

## Cost and scope

On Ubuntu 24.04 the Rust job spent 0m2.785s on `make build test`. The other job spent 0m55.396s on `make check` after setup. Lean module checks: 27 modules in 31.193 s. Setup and negative controls are outside these timers. Hardware is recorded for the Rust job only. A single shared-runner observation cannot estimate a speedup or development effort.

Reproduce with the [pinned setup and commands](../docs/verification-guide.md) on the measured revision. The proof establishes a relation between synthetic aggregate balances, supply and reported flows. It leaves token custody, individual positions, market value and the compiler-to-binary path outside its scope.
