# Conversions, settlement and liquidity histories

[Revision 36de0eb](https://github.com/Atvee/LeanDeFi/commit/36de0ebcbabcecbd41c8447d18e069b5eca2fabb) passed [CI run 52980391725](https://github.com/Atvee/LeanDeFi/actions/runs/52980391725) on 31 December 2026. The [observations](evidence/36de0eb.json) preserve test names, seed summaries, timings, control outcomes and the reported axiom set for every theorem. The [previous study](wide-arithmetic.md) measures a different revision.

## Findings

| Observation | Previous study | This run |
|---|---:|---:|
| Public Rust functions with generated contracts | 16 of 30 | 19 of 31 |
| Audited theorems, including helper lemmas | 61 | 83 |
| Passing Rust tests | 18 | 22 |
| Arithmetic and transfer reference rows | 25,550 | 37,175 |
| Single-order pool comparisons | 3,600 | 3,600 |
| Successive states in the liquidity replay | — | 4,096 |

The three additional contracts are `unsigned`, `rescale` and `trade`. The first two moved into the ledger and remain available through the math crate. The third is a new settlement function. The [registry](registry.json) counts each implementation once and includes public getters in its denominator.

### Decimal conversion

The finite powers-of-ten table agrees with checked exponentiation over the supported decimal range. The Rust test examines all 256 possible single counts and confirms refusal outside the range. [Lean](../verification/LeanDeFi/Refinement/Conversions.lean) checks the twenty table values by reduction and proves the composed rescaling contract for all amounts, both exponent bytes and both rounding modes. It also separates negative input from positive overflow for signed conversion. The independent reference includes both i128 endpoints and one unit above u64 maximum.

### Settlement and a control that preserves the product

The [trade proof](../verification/LeanDeFi/AMM/Settlement.lean) establishes the exact reserves, input, payout and retained fee or the precise refusal for positive reserves. Reversing sides changes which asset is debited. The ordered payment amounts must stay attached to the correct assets. [Mixed histories](../verification/LeanDeFi/AMM/Mixed.lean) retain positive reserves and a nondecreasing product through any finite sequence of generated trades, including failures that retain the original state.

A disposable variation interchanged the reported gross and payout in the Y-input branch without changing either reserve. Product checks by themselves cannot distinguish this change. The targeted Rust test failed and the unchanged `trade_refines` theorem rejected the retranslated program. Changed support modules compiled before the target theorem was checked. This isolates a financial postcondition that a weaker invariant leaves unspecified.

| Single change | Rust control | Lean control |
|---|---|---|
| Saturating debit | Rejected | Not run |
| Debit replaced by addition | Not run | Rejected |
| Increment ceiling by two | Rejected | Rejected |
| Inverted remainder guard | Rejected | Not run |
| Interchanged receipt amounts | Rejected | Rejected |

Both techniques detected both shared changes. This small controlled set cannot support a comparative defect-detection rate. The additional evidence from Lean is coverage of every input in each theorem's domain, subject to the trusted translation and specification.

### Liquidity

Starting from 100,003 X, 200,003 Y, 100,003 shares and a 37 bps fee, the [Rust example](../crates/leandefi-amm/examples/history.rs) cycles through deposits, exact-input orders, withdrawals and exact-output orders. The [Python replay](../tests/liquidity.py) independently computes both liquidity legs, uses the single-order price oracle, carries the supply across orders and compares the state after every operation. Its rational product per squared share never decreased. The raw product fell on 1,024 steps. The final state was 97,655 X, 205,905 Y and 98,364 shares.

The [liquidity theorem](../verification/LeanDeFi/AMM/Liquidity.lean) combines generated trade executions with explicit mathematical mint and burn events. It compares backing across changes in supply. Actual Rust liquidity admission, spending limits and the public API adapter still require refinement proofs. The quantity measures reserve backing under the model and gives no guarantee about token prices or returns.

## Reproduction and conditions

Use the [setup guide](../docs/verification-guide.md) and [tool pins](../versions.json). Run `make setup`, `make check`, `make variations`, `make proof-variation`, `make simulate` and `make benchmark` from the project root. Use `python3 tests/liquidity.py` to repeat only the mixed trace. The three deterministic seeds are 4626001, 20261231 and 0x5a17f00d46260001 respectively. Reference counts include repeated boundaries and dependent states.

The [Rust job](https://github.com/Atvee/LeanDeFi/actions/runs/52980391725/job/164037848478) used Ubuntu 24.04, Rust 1.85.1, four logical CPUs on an AMD EPYC 9V74 and 15 GiB RAM. The timed `make build test` took 3.003 seconds. A single benchmark run measured 3,782,152 ns for 1,000,000 floor multiply-divides including harness overhead. This single observation does not estimate sustained performance.

The separate [Lean job](https://github.com/Atvee/LeanDeFi/actions/runs/52980391725/job/164037848852) restored its dependency cache and used Lean 4.38.0-rc2 on x86-64 Linux, two Lean threads and two Cargo jobs. Checking the 23 modules under Lake took 20.006 seconds. The entire `make check` after setup took 35.833 seconds, including Rust checks, fresh extraction, compilation, audit and registry validation. Proof variations were timed separately by CI. Results from these jobs do not measure developer effort or performance on Apple Silicon.
