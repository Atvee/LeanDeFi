import LeanDeFi.Specifications.Entitlement
import Mathlib.Tactic.Ring

namespace LeanDeFi

/-- For a positive supply the cash shortfall is strictly less than one asset unit. -/
theorem entitlement_error (a s h : Nat) (hs : 0 < s) :
    (entitlement a s h : ℚ) ≤ (h : ℚ) * a / s ∧
      (h : ℚ) * a / s < (entitlement a s h : ℚ) + 1 := by
  simpa only [entitlement, Nat.cast_mul] using floor_rational (h * a) s hs

/-- A positive holding consumes all assets precisely when it is the whole
    supply. This excludes a one-sided remainder after a funded redemption. -/
theorem entitlement_limits {a s h : Nat} (ha : 0 < a) (hs : 0 < s) (hh : h ≤ s) :
    entitlement a s h ≤ a ∧ (entitlement a s h = a ↔ h = s) := by
  by_cases full : h = s
  · subst h
    simp [entitlement, Nat.mul_comm s a, Nat.mul_div_cancel _ hs]
  have strict : entitlement a s h < a := by
    apply (Nat.div_lt_iff_lt_mul hs).2
    rw [Nat.mul_comm a s]
    exact Nat.mul_lt_mul_of_pos_right (by omega) ha
  omega

/-- On a known holding, all aggregate error checks reduce to one dust test.
    In particular a positive payout cannot strand assets without shares. -/
theorem redeem_decision {a s h : Nat} (valid : a = 0 ↔ s = 0)
    (bound : a ≤ limit) (hh : h ≤ s) :
    vaultSpec a s (.redeem h) = exitSpec a s h := by
  by_cases empty : s = 0
  · have az := valid.mpr empty
    have hz : h = 0 := by omega
    simp [vaultSpec, vaultPrice, pricedBook, book, exitSpec, entitlement, az, empty, hz]
  have ha : 0 < a := by omega
  obtain ⟨fitAsset, allAssets⟩ := entitlement_limits ha (by omega : 0 < s) hh
  have price : vaultPrice h a s false = some (entitlement a s h) := by
    have upper := le_trans fitAsset bound
    unfold entitlement at upper ⊢
    simp [vaultPrice, empty, fit, upper]
  rw [vaultSpec, ite_eq_right (Nat.not_lt.mpr hh), price]
  simp only [pricedBook, book, Bool.false_eq_true, ↓reduceIte, exitSpec]
  by_cases zero : entitlement a s h = 0
  · simp [zero]
  have pos : h ≠ 0 := by
    intro z
    simp [entitlement, z] at zero
  have validNext : a - entitlement a s h = 0 ↔ s - h = 0 := by omega
  simp [zero, pos, fitAsset, hh, closeTotals, validNext]

/-- Each nonzero slot contributes at most s-1 numerator units of residue.
    Zero slots contribute exactly zero regardless of book capacity. -/
theorem quote_residues (a s : Nat) (xs : List Nat) (hs : 0 < s) :
    quotedSum a s xs * s ≤ xs.sum * a ∧
    xs.sum * a ≤ quotedSum a s xs * s + activeCount xs * (s - 1) := by
  induction xs with
  | nil => simp [quotedSum, activeCount]
  | cons h xs ih =>
    by_cases z : h = 0
    · subst h
      simpa [quotedSum, activeCount, entitlement] using ih
    have count : activeCount (h :: xs) = activeCount xs + 1 := by
      simp [activeCount, z]
    have sum : quotedSum a s (h :: xs) = entitlement a s h + quotedSum a s xs := by
      simp [quotedSum]
    have bounds : entitlement a s h * s ≤ h * a ∧ h * a < (entitlement a s h + 1) * s :=
      floor_bounds (h * a) s hs
    rw [Nat.add_mul, Nat.one_mul] at bounds
    rw [sum, count, List.sum_cons, Nat.add_mul, Nat.add_mul, Nat.add_mul, Nat.one_mul]
    omega

/-- For k active accounts, the joint same-state shortfall is at most k-1.
    This is a bound on independent quotes, not on the payouts of a changing book. -/
theorem snapshot_shortfall {a s : Nat} {xs : List Nat}
    (hs : 0 < s) (total : xs.sum = s) :
    quotedSum a s xs ≤ a ∧ a < quotedSum a s xs + activeCount xs := by
  have active : 0 < activeCount xs := by
    have aux (ys : List Nat) (h : activeCount ys = 0) : ys.sum = 0 := by
      induction ys with
      | nil => rfl
      | cons y ys ih =>
        by_cases z : y = 0
        · subst y
          have noTail : activeCount ys = 0 := by simpa [activeCount] using h
          simpa using ih noTail
        · simp [activeCount, z] at h
    by_contra bad
    have := aux xs (by omega)
    omega
  obtain ⟨lo, hi⟩ := quote_residues a s xs hs
  rw [total, Nat.mul_comm s a] at lo hi
  refine ⟨Nat.le_of_mul_le_mul_right lo hs, ?_⟩
  have strict := Nat.mul_lt_mul_of_pos_left (by omega : s - 1 < s) active
  by_contra bad
  have opp := Nat.mul_le_mul_right s (Nat.le_of_not_lt bad)
  rw [Nat.add_mul] at opp
  omega

/-- Raising the backing per share cannot reduce the floor payout at a fixed holding. -/
theorem entitlement_mono {a s x t : Nat} (h : Nat) (hs : 0 < s) (ht : 0 < t)
    (rate : a * t ≤ x * s) :
    entitlement a s h ≤ entitlement x t h := by
  apply (Nat.le_div_iff_mul_le ht).2
  apply Nat.le_of_mul_le_mul_right _ hs
  calc
    _ = entitlement a s h * s * t := by ring
    _ ≤ h * a * t := Nat.mul_le_mul_right t (floor_bounds (h * a) s hs).1
    _ = h * (a * t) := by ring
    _ ≤ h * (x * s) := Nat.mul_le_mul_left h rate
    _ = _ := by ring

end LeanDeFi
