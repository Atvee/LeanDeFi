# Vault dispatch, signed flows and aggregate conservation

[Measured revision bda245f](https://github.com/Atvee/LeanDeFi/commit/bda245fe35c1b3df6c61613c0bbaa090b39409ca) passed [both CI jobs](https://github.com/Atvee/LeanDeFi/actions/runs/53156962228) on 1 January 2027. The [observations](evidence/bda245f.json) include timings, machine details for the Rust worker, executed tests and controls, and the axiom report by theorem. The [public pool study](liquidity-refinement.md) provides the preceding measurement.

## Scope and result

The public vault crate re-exports a single [Rust implementation](../crates/ledger/src/vault.rs). [The translation](../verification/snapshots/Ledger.lean) covers initialization, reading totals, conversion in both directions and the dispatcher. The [result contracts](../verification/LeanDeFi/Vault/Refinement.lean) check the exact amounts, remaining totals and typed refusals. The [history proof](../verification/LeanDeFi/Vault/History.lean) requires a valid initial pair and applies the new totals on success only.

| Observation | Preceding run | Vault run |
|---|---:|---:|
| Public functions with generated contracts, classified after the run | 26 of 31 | 31 of 31 |
| Audited project theorems | 99 | 113 |
| Passing Rust tests | 25 | 25 |
| Independent vault comparisons | 3,520 | 3,520 |
| Isolated changes caught by targeted Rust tests | 5 | 6 |
| Retranslated changes caught by the designated Lean contracts | 4 | 5 |

The measured checkout retained 26 registry contracts pending the successful audit. The updated [matrix](verification-matrix.md) adds five after this run. A registered implementation contract covers its stated input domain, including any hypotheses. This inventory counts named public functions, including getters. It says nothing about the percentage of possible financial properties proved.

## Independent validation

The [reference](../tests/vault.py) uses signed exact fractions. The [specification](../verification/LeanDeFi/Specifications/Vault.lean) uses unsigned flows and separate integer rounding rules. Each input row constructs the requested vault and evaluates the action if construction succeeds. Both the earlier and the extracted implementations matched all 3,520 rows. There were 990 successes, 524 Dust results, 711 InvalidTotals, 667 Overflow and 628 Insufficient. InvalidTotals includes both inconsistent initial balances and one-sided residuals. The observations cannot establish equivalence between every execution of the old and new implementations.

Consider minting one share with 10 assets and three shares outstanding. The exact cost is 10/3. Paying three lowers the backing from 10/3 to 13/4 despite internally consistent totals. The required cost is four. The targeted Rust test rejected rounding down. The same source change was independently translated, compiled and checked with the original `apply_refines` contract. The contract failed in the designated theorem. The result distinguishes an economic rounding rule from mere consistency of the resulting pair. The sample of changes is too small for defect detection rate estimates.

For successful changes, the proof equates reported flows to the balance differences and requires positive flow magnitudes. The history conclusion is narrower. The balances agree on emptiness after every finite sequence under the commit policy. There is no theorem about an owner's authorization, external transfers, market returns or a live token standard.

## Reproduction and cost

Use the [pinned instructions](../docs/verification-guide.md) on the measured revision. The Ubuntu Rust job recorded 0m3.582s for `make build test`. The Lean job recorded 0m56.643s for `make check` after setup. Its module timer reported 30 modules in 35.175 s. The runs used two Cargo build jobs and two Lean threads. The proof variation checks are separate. Timings are individual shared-runner measurements, unsuitable for estimating Mac performance or proof authoring effort.

