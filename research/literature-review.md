# From ideal markets to bounded Rust

Focused technical review, 31 December 2026. The scope is public source, tool documentation and directly relevant primary research. This is a feasibility review, without a systematic-review or priority claim.

## Research context

Pusceddu and Bartoletti, [Formalizing Automated Market Makers in the Lean 4 Theorem Prover](https://arxiv.org/abs/2402.06064), already formalize a constant-product exchange in Lean and prove economic properties. LeanDeFi therefore treats the mathematical invariant as prior work. The engineering question is how a finite register calculation, including its rejections, connects to that invariant.

Zhang, Chen and Park, [Formal Specification of Constant Product Market Maker Model and Implementation](https://raw.githubusercontent.com/runtimeverification/verified-smart-contracts/uniswap/uniswap/x-y-k.pdf), analyze integer rounding in constant-product implementations. A useful methodological consequence is to state whether a bound is relative to the ideal fee or to a rounded effective input. A one-unit output bound at the second stage does not bound the combined loss against continuous pricing.

Ho and Protzenko, [Aeneas: Rust Verification by Functional Translation](https://arxiv.org/abs/2206.07185), PACMPL, ICFP 2022, describe the functional interpretation of safe Rust that motivates this study. The generated operations return an outer execution result. Failure of a financial precondition is represented inside it. This distinction makes it possible to specify a successful rejection, such as declining an overdraft, without allowing an execution failure to satisfy the contract.

[ERC-4626](https://eips.ethereum.org/EIPS/eip-4626) motivates direction-specific rounding in a share ledger. LeanDeFi isolates the accounting, excludes external transfers and rejects zero legs. It implements no external-token standard. The [Verified zk(E)VM organization](https://github.com/Verified-zkEVM) illustrates component-level formalization across related projects. Licenses and proof scope vary by repository. No code from that organization is incorporated.

## Alternatives and selection

| Resource | Fit for this study | Adoption |
|---|---|---|
| [Rust](https://github.com/rust-lang/rust) | Ownership and bounded integer operations make a small functional interface convenient. Default arithmetic behavior alone is insufficient for financial errors. | Cargo 1.85.1 toolchain, upstream MIT/Apache-2.0 terms with component exceptions |
| [Charon](https://github.com/AeneasVerif/charon/tree/bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9) | Extracts compiler MIR into LLBC. Requires a matched rustc. | Apache-2.0, shipped with the selected Aeneas release |
| [Aeneas](https://github.com/AeneasVerif/aeneas/tree/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95) | Directly imports the functional translation into Lean. Supports the checked primitive calls, option matches and tuples actually used here. | Apache-2.0, primary pipeline |
| [Lean](https://lean-lang.org/) and [Mathlib](https://github.com/leanprover-community/mathlib4/tree/3b556f815b813d7d43e156c4ffc2c07abb413ce0) | Exact arithmetic, ordered fields, inductive relations and kernel checking. | Apache-2.0 projects. Paired versions taken from the Aeneas backend |
| [hax](https://github.com/pereq-dev/hax) | The supplied cryspen URL redirects here. The project also documents tool management for Charon and Aeneas. A further driver adds another version boundary. | Apache-2.0, evaluated from documentation only |
| [Kani](https://github.com/model-checking/kani) | Bit-precise Rust model checking could complement the extracted contracts, especially for casts. The harness and unwind obligations would require separate evidence. | Comparison only |
| [Proptest](https://github.com/proptest-rs/proptest) | Generated inputs and automatic shrinking are valuable for future state traces. The present bounded domains allow exhaustive grids, replayable generators and exact independent oracles without extra Cargo dependencies. | Comparison only |

[Uniswap V2 core](https://github.com/Uniswap/v2-core) lists GPL-3.0 and motivates the constant-product reference. The [V3 license](https://github.com/Uniswap/v3-core/blob/main/LICENSE) and [GMX Synthetics license](https://github.com/gmx-io/gmx-synthetics/blob/main/LICENSE) carry Business Source terms with GPL v2-or-later change clauses and stated change dates of April 2023 and August 2026 respectively. File-specific terms can differ. These repositories are conceptual references only. No protocol source is imported. Concentrated liquidity, funding and liquidations are outside this experiment.

## Compatibility evidence

The [release archive](https://github.com/AeneasVerif/aeneas/releases/tag/nightly-2026.12.31-f06cd91), [Charon pin](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/charon-pin), [extractor compiler](https://github.com/AeneasVerif/charon/blob/bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9/charon/rust-toolchain), [backend lock](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/backends/lean/lake-manifest.json) and [Mathlib toolchain](https://github.com/leanprover-community/mathlib4/blob/3b556f815b813d7d43e156c4ffc2c07abb413ce0/lean-toolchain) establish a matching candidate set. [Experimental results](experimental-results.md) distinguish source inspection from actual execution. No claim is made about all safe Rust or arbitrary versions.

## Candidate contribution

A narrowly scoped replication package can compare conserved quantities, exact rejection conditions, specification-only lemmas and generated-code theorems for the same accounting tasks. The reusable contribution is the evidence linking each claim to a program, a proof obligation and a numerical boundary. Establishing novelty would require a broader comparison with current verified financial libraries.
