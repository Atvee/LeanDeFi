# Verification matrix

The status covers only the named Rust function. A model lemma alone does not grant implementation coverage. Full assumptions, tests and limits are in [registry.json](registry.json).

| Component | Rust function | Specification | Success condition | Status | Related theorems |
|---|---|---|---|---|---|
| ledger | `credit` | fit(a+b) | sum ≤ 2^64−1 | implementation_refinement_proved | `credit_refines` |
| ledger | `debit` | some(a−b) iff b ≤ a | b ≤ a | implementation_refinement_proved | `debit_refines` |
| ledger | `product` | fit(a×b) | product ≤ 2^64−1 | implementation_refinement_proved | `product_refines` |
| ledger | `quotient` | floor(a/b) for b > 0 | b ≠ 0 | implementation_refinement_proved | `quotient_refines`, `quotient_bound`, `floor_bounds`, `floor_rational`, `monotone_floor` |
| ledger | `transfer` | (a−n,b+n) or reject both | n ≤ a, b+n ≤ 2^64−1 | implementation_refinement_proved | `transfer_refines`, `rejected_iff`, `step_total`, `step_refines`, `post_valid`, `history_valid`, `trace_valid` |
| leandefi-math | `mul_div` | fit(round(ab/d)) | d > 0 and rounded result fits | tested | `floor_bounds`, `ceil_bounds`, `exact_when_divisible` |
| leandefi-math | `ceil_div` | fit(ceil(a/d)) | d > 0 | tested | `ceil_bounds` |
| leandefi-math | `fixed_mul` | fit(round(ab/10^9)) | result fits | tested | — |
| leandefi-math | `fixed_div` | fit(round(a×10^9/b)) | b > 0 and result fits | tested | — |
| leandefi-math | `percent` | round(a×p/100) | p ≤ 100 | tested | — |
| leandefi-math | `bps` | round(a×p/10000) | p ≤ 10000 | tested | — |
| leandefi-math | `rescale` | fit(round(a×10^to/10^from)) | both exponents ≤ 19 and result fits | tested | — |
| leandefi-math | `narrow` | fit(x) | u128 input fits u64 | tested | — |
| leandefi-math | `unsigned` | fit(x) if x ≥ 0 | i128 input in u64 range | tested | — |
| ledger | `swap_core` | (x+g, y−floor(ye/(x+e))) | x,y positive, e≤g, ye and x+g fit | implemented | `ideal_product`, `quote_lt`, `quote_mono`, `quote_error`, `net_le`, `product_nondecreasing` |
