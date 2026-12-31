import Mathlib.Algebra.Order.Field.Rat
import Mathlib.Data.Nat.Basic
import Mathlib.Tactic.NormNum

namespace LeanDeFi

/-- The residual is measured in numerator units. -/
theorem floor_bounds (n d : Nat) (hd : 0 < d) :
    n / d * d ≤ n ∧ n < (n / d + 1) * d := by
  have h := Nat.mod_add_div n d
  have hr := Nat.mod_lt n hd
  rw [Nat.add_mul, Nat.one_mul, Nat.mul_comm (n / d) d]
  omega

/-- Rounding up never adds an extra unit at exact multiples. -/
def roundUp (n d : Nat) : Nat := n / d + if n % d = 0 then 0 else 1

theorem ceil_bounds (n d : Nat) (hd : 0 < d) :
    n ≤ roundUp n d * d ∧ roundUp n d * d < n + d := by
  have h := Nat.mod_add_div n d
  have hr := Nat.mod_lt n hd
  unfold roundUp
  split <;> rw [Nat.add_mul, Nat.mul_comm (n / d) d] <;> simp only [zero_mul, one_mul] <;> omega

theorem exact_when_divisible (n d : Nat) (h : d ∣ n) :
    roundUp n d = n / d ∧ n / d * d = n := by
  have hz := Nat.mod_eq_zero_of_dvd h
  exact ⟨by simp [roundUp, hz], Nat.div_mul_cancel h⟩

theorem monotone_floor (a b d : Nat) (h : a ≤ b) :
    a / d ≤ b / d := Nat.div_le_div_right h

/-- Convert the discrete residual bound into an error smaller than one real unit. -/
theorem floor_rational (n d : Nat) (hd : 0 < d) :
    (↑(n / d) : ℚ) ≤ (n : ℚ) / d ∧ (n : ℚ) / d < ↑(n / d) + 1 := by
  have hp : (0 : ℚ) < d := by exact_mod_cast hd
  obtain ⟨lo, hi⟩ := floor_bounds n d hd
  constructor
  · apply (le_div_iff₀ hp).2
    exact_mod_cast lo
  · apply (div_lt_iff₀ hp).2
    exact_mod_cast hi

/-- Upscaling before downscaling loses nothing in the unbounded model. -/
theorem scale_round_trip (x places : Nat) :
    x * 10 ^ places / 10 ^ places = x :=
  Nat.mul_div_cancel x (Nat.pow_pos (by decide))

/-- Even maximal stored factors have an exact product in 128 bits. -/
theorem wide_product_fits {x y : Nat} (hx : x < 2^64) (hy : y < 2^64) :
    x * y < 2^128 := by
  have h := Nat.mul_le_mul (show x ≤ 18446744073709551615 by omega)
    (show y ≤ 18446744073709551615 by omega)
  omega

end LeanDeFi
