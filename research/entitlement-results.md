# How much can each vault holder redeem?

[Measured revision c8c3d34](https://github.com/Atvee/LeanDeFi/commit/c8c3d34089792d413d7b5119e3c71920b22626e9) passed [both GitHub Actions jobs](https://github.com/Atvee/LeanDeFi/actions/runs/53312206875) on 2 January 2027. The [archived observations](evidence/c8c3d34.json) record the source revision, toolchain, proof dependencies, tests, comparison counts and machine measurements. The [experiment protocol](entitlement-protocol.md) describes the acceptance criteria. The [preceding study](transfer-results.md) established the aggregate rate comparison used here.

## Main finding

A holder with $h$ shares in a vault with $A$ assets and $S>0$ shares receives $\lfloor hA/S\rfloor$ asset units on a successful full exit. Lean checks this result against a fresh translation of [the Rust operation](../crates/ledger/src/positions.rs), including the updated totals, the selected balance and all untouched balances. Three different assumptions matter.

| Starting point | Guarantee |
|---|---|
| Any input book | An unknown index returns UnknownOwner. A known index dispatches redemption for the exact held shares. |
| Valid, reconciled book with a known slot | Zero payout returns Vault(Dust). Otherwise the exact floor payout succeeds, burns the full balance and leaves no shares at that slot. |
| Reachable from the empty owned constructor | Assets cover supply in raw units. Every positive holding has a positive payout of at least the numeric share count. |

The last comparison concerns internal accounting units only. It says nothing about the market value of either asset. Share and asset decimal scales are fixed by this synthetic model.

## Why the order matters

Start with three shares, distribute them as two and one, and bring the assets to ten with a donation of seven. The initial floor quotes are six and three. They sum to nine. In a committed exit sequence the second holder faces a new price.

| Exit order | Two-share holder | One-share holder | Total |
|---|---:|---:|---:|
| Independent probes | 6 | 3 | 9 |
| Two-share holder first | 6 | 4 | 10 |
| One-share holder first | 7 | 3 | 10 |

For $k$ positive balances, simultaneous floor quotes leave at most $k-1$ asset units unquoted. Zero balances do not enlarge this bound. The [four-holder test](../crates/ledger/tests/entitlements.rs) attains the bound at seven assets and four equal claims. In a sequence consisting only of full holder exits and retained errors that ends at zero supply, the actual receipts sum to the full starting assets. A later accepted exit over a live interval at the same holding cannot pay less than the initial floor quote. These results allow the allocation among holders to depend on the exit order.

## Proof structure

1. [The list model](../verification/LeanDeFi/Vault/Entitlement.lean) proves the one-unit rational rounding error, reduction of the aggregate decision to the dust test, and the joint bound by summing individual division remainders.
2. [The generated-code proof](../verification/LeanDeFi/Refinement/Redemption.lean) follows the bounds check and read, applies the original generated action contract, and observes that debiting a slot by its entire balance leaves zero. An invalid-index refusal corresponds to retaining the prior state.
3. [Reachability](../verification/LeanDeFi/Vault/Reachability.lean) treats empty issuance separately from live steps. Cross multiplication works for the latter. The initial constructor and every re-entry establish unit backing for the former.
4. [The exit history](../verification/LeanDeFi/Vault/ExitHistory.lean) accumulates actual returned amounts. Induction gives conservation at every prefix, including errors. The final payout equality assumes the trace ends with zero supply. No theorem says an arbitrary schedule must reach that state.

See the [derivation](../docs/mathematical-model.md#what-an-individual-can-redeem) and [replay instructions](../docs/developer-guide.md#compare-a-quoted-exit-with-an-actual-exit).

## Observed execution

The [paired replay](../tests/entitlements.py) used seed 20270103. Six directed allocations and 506 generated ones were each exercised twice, in one shuffled order and its reverse. Each order visited eight slots and one invalid index as probes and again as exits. All 26,124 rows, including setup transfers and donations, were compared field by field against a separate exact-rational model. Errors had to retain the original book.

- 303 of 512 portfolios paid a different amount to at least one holder under reversal. Both orders exhausted each nonempty book.
- The largest observed gap was 6 asset units. The theoretical bound depends on the number of positive balances in the individual book.
- Two separate mixed histories provided 93,904 comparisons where the same slot held an unchanged positive balance across a live step. Its floor payout rose in 10,412 comparisons and never fell. These are additional checks within the existing rows.

The [Rust control](../tests/variations.py) reinterprets the balance as assets to withdraw. Such an action can appear correct at unit price. A targeted test at a non-unit price rejected it. The [proof control](../tests/proof_variation.py) successfully translated and elaborated the changed program, then observed the error inside `redeem_all_refines`. These are controlled functional variations on local copies.

| Observation | Prior study | This study |
|---|---:|---:|
| Registered contracts after classification | 40 of 40 | 41 of 41 |
| Audited project theorems including helpers | 162 | 183 |
| Rust tests | 34 | 38 |
| Comparisons and replay steps | 64,411 | 90,535 |
| Rust controls rejected | 9 | 10 |
| Retranslated controls rejected | 8 | 9 |

The measured commit retained the new operation at implemented status until its proofs and controls passed. The [reporting registry](registry.json) adds the new claim and lists the assumptions. A count of named operations includes readers and wrappers. It is independent of branch or line coverage.

## Cost and reproducibility

The Rust runner reported Intel(R) Xeon(R) 6975P-C, 4 logical CPUs and 15 GiB of memory. Its build and test command took 3.751 s. After one warm-up, the median of 21 release loops of one million floor multiply-divides was 3,164,175 ns. The interquartile range was 44,724 ns. This timing measures the existing arithmetic loop.

On a separate Ubuntu 24.04 runner, `make check` took 99.617 s after setup. Lean checked 45 modules in 67.534 s. The table records the six stages in order. The memory column uses the raw child-resource field supplied by this runner. It is a per-stage high-water reading. Values are neither summed nor presented as total machine usage.

| Stage | Wall seconds | Raw ru_maxrss |
|---|---:|---:|
| fmt | 8.235 | 464,848 |
| lint | 0.754 | 209,916 |
| build | 3.245 | 217,420 |
| test | 2.218 | 162,188 |
| docs | 0.794 | 270,932 |
| verify | 84.069 | 2,173,772 |

[Change size](https://github.com/Atvee/LeanDeFi/compare/8f825856d36bfb6399a329e0410dc7557b053596...c8c3d34089792d413d7b5119e3c71920b22626e9) before reporting totaled 13 added Rust implementation lines and 464 added authored Lean lines. Neither group had deletions. The Lean changes include reused-operation properties, comments and imports. No developer-hour estimate follows from those counts.

To reproduce, follow the [host protocol](methodology.md#host-replication) on the measured commit. Recount the archive from the reporting checkout using `python3 scripts/observations.py research/evidence/c8c3d34.json`. Shared CI does not substitute for independent replication on a Mac or a fixed Linux machine. External token custody, identity checks and compiled binary equivalence remain outside the claims.
