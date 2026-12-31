# Widened arithmetic and swap pricing

This study records the previous revision. See the [subsequent settlement study](conversions-settlement.md) for the extended guarantees.

The [measured revision](https://github.com/Atvee/LeanDeFi/commit/115bddadef2b6d8cc679c4328a0ceb08f71f5498) passed [both CI jobs](https://github.com/Atvee/LeanDeFi/actions/runs/52973257928) on 31 December 2026. [Extracted observations](evidence/115bdda.json) include the individual tests, operation counts, benchmark sample, controls and transitive axioms for every theorem. The [initial study](experimental-results.md) remains a separate baseline.

## What changed

| Observation | Initial study | This experiment |
|---|---:|---:|
| Rust tests | 12 | 18 |
| Arithmetic and transfer reference rows | 25,260 | 25,550 |
| Public AMM reference rows | — | 3,600 |
| Theorems audited | 37 | 61 |
| Public Rust operations with generated-code contracts | 7 of 28 | 16 of 30 |
| Largest reserve supported | 2³²−1 | 2⁶⁴−1 |

The denominator includes accessors. Nine additional contracts cover seven arithmetic functions and two swap functions. The measured run reported 15 registered implementation contracts because the new exact-cost theorem was awaiting a successful check. It passed that run’s audit alongside the other theorems. The [current matrix](verification-matrix.md) records that final classification. Helpers and model lemmas count toward the theorem inventory only.

## What the experiments establish

- At the upper boundary, the floor of $(M-1)^2/(M-2)$ equals $M=2^{64}-1$. The ceiling cannot be represented. The [widened implementation](../verification/LeanDeFi/Refinement/Wide.lean) returns the specified outcome in each mode. The same theorem covers arbitrary representable operands, including a zero denominator.
- For positive reserves, the [input proof](../verification/LeanDeFi/AMM/Input.lean) determines either an exact fill or the specified rejection. [The history argument](../verification/LeanDeFi/AMM/History.lean) includes rejections and admits direction changes. Liquidity events remain outside the relation.
- [The price proof](../verification/LeanDeFi/AMM/Cost.lean) connects both ceiling divisions to the minimum gross input for a valid target and fee, with positive starting reserves. The final exact-output settlement is tested at the public API.
- With seed 4626001, 25,550 arithmetic and transfer rows matched. With seed 20261231, 1,800 exact-input and 1,800 exact-output comparisons matched. The second reference uses an independently rounded remaining reserve and a binary search. The [oracle](../tests/quotes.py) counts repeated boundary cases separately. These are deterministic examples drawn from synthetic inputs.

## Controlled changes

| Change in a disposable copy | Rust test | Lean contract |
|---|---|---|
| Saturate an overdraft | Rejected by `boundary_cases` | Not run |
| Replace debit with addition | Not run | Rejected by `debit_refines` |
| Add two on a nonzero remainder | Rejected by `rounding_sandwich` | Rejected by `finish_refines` |
| Reverse the zero remainder check | Rejected by `rounding_sandwich` | Not run |

Both changed Lean inputs were translated from Rust and elaborated successfully before the unchanged contracts failed. A specific mismatch was required inside each target theorem. The one change common to both experiments was detected by both techniques. This design cannot estimate relative detection rates. The extra evidence from the proofs is universal quantification over the specified domain.

## Conditions and measurements

The [Rust job](https://github.com/Atvee/LeanDeFi/actions/runs/52973257928/job/164014180773) used Ubuntu 24.04, 4 logical CPUs, Intel(R) Xeon(R) 6973P-C, 15 GiB of memory and rustc 1.85.1 (4eb161250 2025-03-15). Wall time for `make build test` was 1.798 s. One release benchmark measured 2,930,181 ns for 1,000,000 floor multiply-divides including loop and optimization barriers. No throughput comparison is justified by one sample.

The [Lean job](https://github.com/Atvee/LeanDeFi/actions/runs/52973257928/job/164014181248) used Lean (version 4.38.0-rc2, x86_64-unknown-linux-gnu, commit f0762daa887268d43a6198ba4c4eed7f8e3ad59b, Release), two Lean threads and two Cargo build jobs. The dependency cache was restored. Checking 18 Lean modules took 24.994 s. This timer includes Lake invocations and compilation of project modules including generated code. The full `make check` took 43.751 s after setup and included Rust checks, extraction, module compilation, the axiom audit and registry validation. The controls were separate. Hardware above describes the Rust job only. No Apple Silicon timing, developer-hour estimate or code coverage percentage was measured.

Run the [reproduction sequence](../docs/verification-guide.md) using the [pinned versions](../versions.json). Repeated runs may differ in wall time. The reviewed translation snapshot and the theorem audit remain required on every run.
