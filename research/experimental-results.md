# Initial experimental results

See [widened arithmetic and swap pricing](wide-arithmetic.md) for the subsequent study.

The measured baseline is [dae9e8c](https://github.com/Atvee/LeanDeFi/commit/dae9e8c108ebe2c6ced9ac0c0269c893fd3712fc) on 31 December 2026. [Both CI jobs passed](https://github.com/Atvee/LeanDeFi/actions/runs/52940269546). The [extracted log data](evidence/dae9e8c.json) preserve the test names, theorem dependencies, versions and timing samples.

## Observations

| Check | Observed result | Interpretation |
|---|---|---|
| Rust | 12 passing tests in four crates | Includes a 10,000-request transfer history, 10,000 alternating pool fills, 750 inverse-quote cases and a 32³ vault grid |
| Exact reference | 25,260 matching rows, seed 4626001 | 11 operation selectors. Python arbitrary-precision integers and fractions versus an independent Rust process |
| Translation | Two byte-identical generated modules and matching snapshot | Reproducibility on this runner with the pinned tools |
| Proof checking | 37 named theorems passed | Includes model statements, helper lemmas and generated-function refinement |
| Axiom audit | Only propext, Classical.choice and Quot.sound appeared | No project-specific axiom or unfinished proof was reported |
| Implementation contracts | 7 of 28 registered public functions, including accessors in the denominator | Includes the conditional swap theorem. Counts do not measure the percentage of protocol risk addressed |
| Controlled Rust variations | Both compiled. Both were rejected by the designated test | Saturating overdrafts and reversing the rounding decision were separately introduced in temporary copies |

The [Rust job](https://github.com/Atvee/LeanDeFi/actions/runs/52940269546/job/163904459733) reported Ubuntu 24.04 runner configuration, four logical CPUs, Intel Xeon 6975P-C, 15 GiB memory and rustc 1.85.1. Wall time for `make build test` was 1.465 s after rustup initialization. A single release run of `make benchmark` timed 1,000,000 floor multiply-divides in 3,154,406 ns, excluding compilation. This sample includes loop and black-box overhead. It is insufficient to estimate throughput on a laptop.

The separate [Lean job](https://github.com/Atvee/LeanDeFi/actions/runs/52940269546/job/163904459398) ran the 4.38.0-rc2 Linux x86-64 toolchain, with two Lean threads and cached dependencies. `time python3 scripts/check_lean.py` reported 9.418 s wall time. This excludes tool installation, extraction, cache retrieval and the axiom audit. Its physical host was not identified. Comparing these two durations as a test-versus-proof speed ratio would be misleading.

## Proof sensitivity

In a [separate run at 579f375](https://github.com/Atvee/LeanDeFi/actions/runs/52940517294/job/163905286466), `make proof-variation` replaced checked subtraction by checked addition in a disposable copy. The changed Rust code translated and its generated Lean definitions compiled. The original debit proof then failed on an unsolved goal referring to addition, as required by the experiment. The check rejects unrelated compile failures. This is one observed sensitivity result. It does not by itself demonstrate detection of all bad changes.

## Worked trace

The pool begins with 100,000 X and 200,000 Y at 30 bps. The initial product is 20,000,000,000. These rows are from `make simulate`.

| Input | Gross | Fee | Output | X after | Y after | Product after |
|---|---:|---:|---:|---:|---:|---:|
| X | 1,000 | 3 | 1,974 | 101,000 | 198,026 | 20,000,626,000 |
| Y | 250 | 1 | 126 | 100,874 | 198,276 | 20,000,893,224 |
| X | 320 | 1 | 625 | 101,194 | 197,651 | 20,001,095,294 |

The observed product increased three times. The separate theorem permits equality, covers arbitrary finite sequences of admitted fills and excludes liquidity withdrawals.

## What can be concluded

Tests exercise actual compiled code, including the high-level API. Lean quantifies over the generated kernel's representable inputs and allowed histories. The evidence establishes different kinds of correctness. There is no statistical basis here for a defect-rate reduction, comparative development cost or novelty claim.
