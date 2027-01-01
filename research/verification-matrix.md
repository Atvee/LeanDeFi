# Verification matrix

The status covers only the named Rust function. A model lemma alone does not grant implementation coverage. Full assumptions, tests and limits are in [registry.json](registry.json).

| Component | Rust function | Specification | Success condition | Status | Related theorems |
|---|---|---|---|---|---|
| ledger | `credit` | fit(a+b) | sum ≤ 2^64−1 | implementation_refinement_proved | `credit_refines` |
| ledger | `debit` | some(a−b) iff b ≤ a | b ≤ a | implementation_refinement_proved | `debit_refines` |
| ledger | `product` | fit(a×b) | product ≤ 2^64−1 | implementation_refinement_proved | `product_refines` |
| ledger | `quotient` | floor(a/b) for b > 0 | b ≠ 0 | implementation_refinement_proved | `quotient_refines`, `quotient_bound`, `floor_bounds`, `floor_rational`, `monotone_floor` |
| ledger | `transfer` | (a−n,b+n) or reject both | n ≤ a, b+n ≤ 2^64−1 | implementation_refinement_proved | `transfer_refines`, `rejected_iff`, `step_total`, `step_refines`, `post_valid`, `history_valid`, `trace_valid` |
| ledger | `mul_div` | fit(round(ab/d)) | d > 0 and rounded result fits | implementation_refinement_proved | `mul_div_refines`, `floor_bounds`, `ceil_bounds`, `exact_when_divisible`, `wide_product_fits`, `widen_exact`, `widened_product`, `divrem_agree`, `finish_refines` |
| ledger | `ceil_div` | fit(ceil(a/d)) | d > 0 | implementation_refinement_proved | `ceil_div_refines`, `ceil_bounds` |
| ledger | `fixed_mul` | fit(round(ab/10^9)) | result fits | implementation_refinement_proved | `fixed_mul_refines` |
| ledger | `fixed_div` | fit(round(a×10^9/b)) | b > 0 and result fits | implementation_refinement_proved | `fixed_div_refines` |
| ledger | `percent` | round(a×p/100) | p ≤ 100 | implementation_refinement_proved | `percent_refines` |
| ledger | `bps` | round(a×p/10000) | p ≤ 10000 | implementation_refinement_proved | `bps_refines` |
| ledger | `rescale` | fit(round(a×10^to/10^from)) | both exponents ≤ 19 and result fits | implementation_refinement_proved | `rescale_refines`, `power10_exact`, `mul_div_refines`, `scale_round_trip` |
| ledger | `narrow` | fit(x) | u128 input fits u64 | implementation_refinement_proved | `narrow_refines` |
| ledger | `unsigned` | fit(x) if x ≥ 0 | i128 input in u64 range | implementation_refinement_proved | `unsigned_refines`, `signed_cast_exact`, `narrow_refines` |
| ledger | `swap_core` | (x+g, y−floor(ye/(x+e))) | x,y positive, e≤g, x+g fits | implementation_refinement_proved | `ideal_product`, `quote_lt`, `quote_mono`, `quote_error`, `net_le`, `product_nondecreasing`, `accepted`, `swap_core_refines`, `pool_step_valid`, `pool_history`, `mul_div_refines` |
| ledger | `swap_input` | inputSpec(x,y,g,fee,minimum) | positive reserves, fee < 10000, sum fits, output positive and ≥ minimum | implementation_refinement_proved | `fee_rounding`, `swap_input_refines`, `effective_refines`, `settle_fill_refines`, `refused`, `input_filled`, `input_step`, `pool_step_valid`, `pool_history` |
| ledger | `exact_cost` | costSpec(x,y,w,fee,maximum) | 0 < w < y, fee < 10000, required input fits and ≤ maximum | implementation_refinement_proved | `exact_cost_refines`, `exact_cost_minimal`, `divide_up`, `inverse_quote_iff`, `inverse_feasible`, `gross_covers_net` |
| ledger | `trade` | tradeSpec(x,y,f,reverse,order) | positive reserves, valid fee, price, capacity, positive payout and limit | implementation_refinement_proved | `trade_refines`, `charge_refines`, `settle_output_refines`, `execute_refines`, `cost_fields`, `output_filled`, `fee_identity`, `execute_balances`, `execute_valid`, `commit_reverse`, `trade_valid`, `retained_view`, `trade_step_valid`, `trade_history` |
| leandefi-amm | `new` | shares=x, one locked | 1<x≤cap, 0<y≤cap, fee<10000 | implementation_refinement_proved | `new_refines` |
| leandefi-amm | `state` | (x,y,supply,fee) | any stored fields | implementation_refinement_proved | `state_refines` |
| leandefi-amm | `quote` | oriented tradeSpec at minimum zero, including fee, supply and errors | input positive, capacity, output positive | implementation_refinement_proved | `quote_error`, `quote_mono`, `product_nondecreasing`, `fee_rounding`, `swap_input_refines`, `input_step`, `trade_refines`, `settle_refines`, `quote_refines`, `settle_event`, `pool_step_event`, `public_pool_history` |
| leandefi-amm | `swap` | oriented tradeSpec with inclusive output minimum and unchanged rate and supply | valid quote and limit | implementation_refinement_proved | `quote_error`, `quote_mono`, `product_nondecreasing`, `swap_input_refines`, `input_step`, `trade_refines`, `settle_refines`, `swap_refines`, `settle_event`, `pool_step_event`, `public_pool_history` |
| leandefi-amm | `exact_out` | g=ceil(10000 ceil(xw/(y−w))/(10000−fee)) | 0<w<y, cost≤maximum, capacity | implementation_refinement_proved | `inverse_quote_iff`, `inverse_feasible`, `roundUp_le_iff`, `exact_cost_minimal`, `trade_refines`, `settle_refines`, `exact_out_refines`, `settle_event`, `pool_step_event`, `public_pool_history` |
| leandefi-amm | `deposit` | charge ceil(reserve×mint/supply) per leg | positive supply and mint, both costs within inclusive limits, costs and sums fit | implementation_refinement_proved | `mint_no_dilution`, `legs_preserve`, `lp_event_valid`, `no_dilution_trans`, `lp_history`, `issue_pair`, `deposit_refines`, `lp_returned`, `deposit_event`, `pool_step_event`, `public_pool_history` |
| leandefi-amm | `withdraw` | release floor(reserve×burn/supply) per leg | 0<burn<supply, both releases positive | implementation_refinement_proved | `burn_no_dilution`, `legs_preserve`, `lp_event_valid`, `no_dilution_trans`, `lp_history`, `payout_leg`, `withdraw_refines`, `lp_returned`, `withdraw_event`, `pool_step_event`, `public_pool_history` |
| ledger | `issue` | (a+da,s+ds) or reject both | both sums fit | implementation_refinement_proved | `issue_refines`, `issue_positive` |
| leandefi-vault | `from_totals` | empty iff both totals zero | both zero or both positive | implementation_refinement_proved | `convert_empty`, `from_totals_refines` |
| leandefi-vault | `totals` | (assets,shares) | any stored fields | implementation_refinement_proved | `totals_refines` |
| leandefi-vault | `to_assets` | round(shares×A/S) | 1:1 empty, otherwise result fits | implementation_refinement_proved | `convert_monotone`, `floor_bounds`, `ceil_bounds`, `to_assets_refines`, `price_refines` |
| leandefi-vault | `to_shares` | round(assets×S/A) | 1:1 empty, otherwise result fits | implementation_refinement_proved | `convert_monotone`, `floor_bounds`, `ceil_bounds`, `to_shares_refines`, `price_refines` |
| leandefi-vault | `apply` | deposit and redeem down, mint and withdraw up | admissible amount, positive legs, representable operations and consistent residual totals | implementation_refinement_proved | `deposit_redeem_bound`, `issue_refines`, `mint_no_dilution`, `burn_no_dilution`, `apply_refines`, `book_refines`, `close_refines`, `assets_known`, `shares_known`, `booked_conserves`, `vault_conserves`, `change_conserves`, `vault_history` |
| positions | `snapshot` | Exact protocol state and ordered balances | any owned snapshot | implemented | — |
| positions | `open_pool` | Allocate supply minus one locked share to founder | valid pool and founder index | implemented | — |
| positions | `open_vault` | Initialize zero assets, zero supply and all balances zero | any account count | implemented | — |
| positions | `provide` | Deposit and credit only the specified owner | successful pool deposit and valid owner credit | implemented | — |
| positions | `remove` | Withdraw and debit only the specified owner | successful withdrawal, known owner, enough personal shares | implemented | — |
| positions | `exchange` | Execute either swap and preserve every share balance | valid pool and accepted order | implemented | — |
| positions | `transact` | Apply the vault action and post the rounded share flow | accepted action and sufficient personal balance for exits | implemented | — |
| positions | `donate` | Increase assets without issuing claims | positive contribution, live vault and sum fits | implemented | — |
