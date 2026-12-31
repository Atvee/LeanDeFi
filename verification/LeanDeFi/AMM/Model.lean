import LeanDeFi.Arithmetic.Rounding
import Mathlib.Tactic.FieldSimp
import Mathlib.Tactic.Linarith
import Mathlib.Tactic.Ring

namespace LeanDeFi

/-- Fee-free invariant for an ideal pool over exact rationals. -/
theorem ideal_product (x y d : ℚ) (hx : 0 < x) (hd : 0 ≤ d) :
    (x + d) * (x * y / (x + d)) = x * y := by
  have h : x + d ≠ 0 := ne_of_gt (add_pos_of_pos_of_nonneg hx hd)
  field_simp

/-- Effective units are rounded down, so the pool keeps the fee rounded up. -/
def netInput (gross fee : Nat) := gross * (10000 - fee) / 10000

theorem net_le (gross fee : Nat) : netInput gross fee ≤ gross := by
  unfold netInput
  have h := Nat.mul_le_mul_left gross (Nat.sub_le 10000 fee)
  exact le_trans (Nat.div_le_div_right h) (by simp)

def quote (x y e : Nat) := y * e / (x + e)

theorem quote_lt (x y e : Nat) (hx : 0 < x) (hy : 0 < y) :
    quote x y e < y := by
  apply (Nat.div_lt_iff_lt_mul (by omega : 0 < x + e)).2
  exact Nat.mul_lt_mul_of_pos_left (by omega) hy

/-- The pool retains the gross amount. Rounding loses less than one output unit. -/
theorem quote_error (x y e : Nat) (hx : 0 < x) :
    (quote x y e : ℚ) ≤ (y : ℚ) * e / (x + (e : ℚ)) ∧
    (y : ℚ) * e / (x + (e : ℚ)) < (quote x y e : ℚ) + 1 := by
  simpa only [quote, Nat.cast_mul, Nat.cast_add] using
    floor_rational (y * e) (x + e) (by omega)

/-- Integer rounding and the retained fee give a one-sided product inequality. -/
theorem product_nondecreasing (x y gross e : Nat)
    (hx : 0 < x) (hy : 0 < y) (he : e ≤ gross) :
    x * y ≤ (x + gross) * (y - quote x y e) := by
  have hq := quote_lt x y e hx hy
  have hs := Nat.sub_add_cancel (Nat.le_of_lt hq)
  have h := (floor_bounds (y * e) (x + e) (by omega)).1
  change quote x y e * (x + e) ≤ y * e at h
  apply le_trans _ (Nat.mul_le_mul_right (y - quote x y e) (Nat.add_le_add_left he x))
  nlinarith only [h, congrArg (fun k => (x + e) * k) hs]

theorem quote_mono (x y a b : Nat) (hx : 0 < x) (hy : 0 < y) (hab : a ≤ b) :
    quote x y a ≤ quote x y b := by
  have hq := quote_lt x y a hx hy
  have h := (floor_bounds (y * a) (x + a) (by omega)).1
  change quote x y a * (x + a) ≤ y * a at h
  apply (Nat.le_div_iff_mul_le (by omega : 0 < x + b)).2
  have hdiff := Nat.mul_le_mul_right (b - a) (Nat.le_of_lt hq)
  have eq := Nat.add_sub_of_le hab
  nlinarith only [h, hdiff, congrArg (fun k => y * k) eq,
    congrArg (fun k => quote x y a * k) eq]

/-- Retaining the fractional part in the pool implements a ceiling fee. -/
theorem fee_rounding (g f : Nat) (hf : f ≤ 10000) :
    g * f ≤ (g - netInput g f) * 10000 ∧
    (g - netInput g f) * 10000 < g * f + 10000 := by
  have total : g * (10000 - f) + g * f = g * 10000 := by
    rw [← Nat.mul_add, Nat.sub_add_cancel hf]
  have h := floor_bounds (g * (10000 - f)) 10000 (by decide)
  have hn := net_le g f
  unfold netInput at hn ⊢
  omega

end LeanDeFi
