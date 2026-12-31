# Verification matrix

The status covers only the named Rust function. A model lemma alone does not grant implementation coverage. Full assumptions, tests and limits are in [registry.json](registry.json).

| Component | Rust function | Specification | Success condition | Status | Related theorems |
|---|---|---|---|---|---|
| ledger | `credit` | fit(a+b) | sum ≤ 2^64−1 | implementation_refinement_proved | `credit_refines` |
| ledger | `debit` | some(a−b) iff b ≤ a | b ≤ a | implementation_refinement_proved | `debit_refines` |
| ledger | `product` | fit(a×b) | product ≤ 2^64−1 | implementation_refinement_proved | `product_refines` |
| ledger | `quotient` | floor(a/b) for b > 0 | b ≠ 0 | implementation_refinement_proved | `quotient_refines`, `quotient_bound`, `floor_bounds`, `floor_rational`, `monotone_floor` |
| ledger | `transfer` | (a−n,b+n) or reject both | n ≤ a, b+n ≤ 2^64−1 | implementation_refinement_proved | `transfer_refines`, `rejected_iff`, `step_total`, `step_refines`, `post_valid`, `history_valid`, `trace_valid` |
| leandefi-math | `mul_div` | fit(round(ab/d)) | d > 0 and rounded result fits | tested | `floor_bounds`, `ceil_bounds`, `exact_when_divisible`, `wide_product_fits` |
| leandefi-math | `ceil_div` | fit(ceil(a/d)) | d > 0 | tested | `ceil_bounds` |
| leandefi-math | `fixed_mul` | fit(round(ab/10^9)) | result fits | tested | — |
| leandefi-math | `fixed_div` | fit(round(a×10^9/b)) | b > 0 and result fits | tested | — |
| leandefi-math | `percent` | round(a×p/100) | p ≤ 100 | tested | — |
| leandefi-math | `bps` | round(a×p/10000) | p ≤ 10000 | tested | — |
| leandefi-math | `rescale` | fit(round(a×10^to/10^from)) | both exponents ≤ 19 and result fits | tested | `scale_round_trip` |
| leandefi-math | `narrow` | fit(x) | u128 input fits u64 | tested | — |
| leandefi-math | `unsigned` | fit(x) if x ≥ 0 | i128 input in u64 range | tested | — |
| ledger | `swap_core` | (x+g, y−floor(ye/(x+e))) | x,y positive, e≤g, ye and x+g fit | implementation_refinement_proved | `ideal_product`, `quote_lt`, `quote_mono`, `quote_error`, `net_le`, `product_nondecreasing`, `accepted`, `swap_core_refines`, `pool_step_valid`, `pool_history` |
| leandefi-amm | `new` | shares=x, one locked | 1<x≤cap, 0<y≤cap, fee<10000 | tested | — |
| leandefi-amm | `state` | (x,y,supply,fee) | valid pool | tested | — |
| leandefi-amm | `quote` | e=floor(g(10000−fee)/10000), out=floor(ye/(x+e)) | input positive, capacity, output positive | tested | `quote_error`, `quote_mono`, `product_nondecreasing`, `fee_rounding` |
| leandefi-amm | `swap` | apply quote if out≥minimum | valid quote and limit | tested | `quote_error`, `quote_mono`, `product_nondecreasing` |
| leandefi-amm | `exact_out` | g=ceil(10000 ceil(xw/(y−w))/(10000−fee)) | 0<w<y, cost≤maximum, capacity | tested | — |
| leandefi-amm | `deposit` | charge ceil(reserve×mint/supply) per leg | positive mint, caps and limits | tested | `mint_no_dilution` |
| leandefi-amm | `withdraw` | release floor(reserve×burn/supply) per leg | 0<burn<supply, both releases positive | tested | `burn_no_dilution` |
| ledger | `issue` | (a+da,s+ds) or reject both | both sums fit | implementation_refinement_proved | `issue_refines`, `issue_positive` |
| leandefi-vault | `from_totals` | empty iff both totals zero | both zero or both positive | tested | `convert_empty` |
| leandefi-vault | `totals` | (assets,shares) | valid snapshot | tested | — |
| leandefi-vault | `to_assets` | round(shares×A/S) | 1:1 empty, otherwise result fits | tested | `convert_monotone`, `floor_bounds`, `ceil_bounds` |
| leandefi-vault | `to_shares` | round(assets×S/A) | 1:1 empty, otherwise result fits | tested | `convert_monotone`, `floor_bounds`, `ceil_bounds` |
| leandefi-vault | `apply` | deposit and redeem down, mint and withdraw up | amounts positive, valid resulting totals | tested | `deposit_redeem_bound`, `issue_refines`, `mint_no_dilution`, `burn_no_dilution` |
