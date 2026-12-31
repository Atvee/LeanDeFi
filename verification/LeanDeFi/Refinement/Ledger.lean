import LeanDeFi.Generated.Ledger
import LeanDeFi.Invariants.Ledger
import LeanDeFi.Arithmetic.Rounding

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- The outer Result must succeed even when the inner Option rejects the input. -/
def Refines (program : Result (Option U64)) (spec : Option Nat) : Prop :=
  ∃ r, program = ok r ∧ r.map (fun x => x.val) = spec

/-- No silent truncation on underflow. -/
theorem debit_refines (a b : U64) :
    Refines (Ledger.debit a b) (debitSpec a.val b.val) := by
  refine ⟨U64.checked_sub a b, ?_, ?_⟩
  · simp [Ledger.debit, lift]
  have h := U64.checked_sub_bv_spec a b
  cases e : U64.checked_sub a b with
  | none =>
    rw [e] at h
    have bad : a.val < b.val := h
    simp [debitSpec, Nat.not_le.mpr bad]
  | some z =>
    rw [e] at h
    have good : b.val ≤ a.val := h.1
    simp [debitSpec, good, h.2.1]

/-- A credit either fits exactly or is rejected. -/
theorem credit_refines (a b : U64) :
    Refines (Ledger.credit a b) (creditSpec a.val b.val) := by
  refine ⟨U64.checked_add a b, ?_, ?_⟩
  · simp [Ledger.credit, lift]
  have h := U64.checked_add_bv_spec a b
  cases e : U64.checked_add a b with
  | none =>
    rw [e] at h
    have bad : limit < a.val + b.val := by simpa only [U64.max_eq, limit] using h
    simp [creditSpec, fit, Nat.not_le.mpr bad]
  | some z =>
    rw [e] at h
    have good : a.val + b.val ≤ limit := by simpa only [U64.max_eq, limit] using h.1
    simp [creditSpec, fit, good, h.2.1]

/-- The bound is checked on the full mathematical product. -/
theorem product_refines (a b : U64) :
    Refines (Ledger.product a b) (productSpec a.val b.val) := by
  refine ⟨U64.checked_mul a b, ?_, ?_⟩
  · simp [Ledger.product, lift]
  have h := U64.checked_mul_bv_spec a b
  cases e : U64.checked_mul a b with
  | none =>
    rw [e] at h
    have bad : limit < a.val * b.val := by simpa only [U64.max_eq, limit] using h
    simp [productSpec, fit, Nat.not_le.mpr bad]
  | some z =>
    rw [e] at h
    have good : a.val * b.val ≤ limit := by simpa only [U64.max_eq, limit] using h.1
    simp [productSpec, fit, good, h.2.1]

/-- Zero is the only rejected denominator. -/
theorem quotient_refines (a b : U64) :
    Refines (Ledger.quotient a b) (floorSpec a.val b.val) := by
  refine ⟨U64.checked_div a b, ?_, ?_⟩
  · simp [Ledger.quotient, lift]
  have h := U64.checked_div_bv_spec a b
  cases e : U64.checked_div a b with
  | none =>
    rw [e] at h
    have bad : b.val = 0 := h
    simp [floorSpec, bad]
  | some z =>
    rw [e] at h
    have good : b.val ≠ 0 := h.1
    simp [floorSpec, good, h.2.1]

/-- A successful translated division has the same sharp rational bound. -/
theorem quotient_bound (a b z : U64) (h : Ledger.quotient a b = ok (some z)) :
    b.val ≠ 0 ∧ (z.val : ℚ) ≤ (a.val : ℚ) / b.val ∧
      (a.val : ℚ) / b.val < (z.val : ℚ) + 1 := by
  obtain ⟨r, eq, spec⟩ := quotient_refines a b
  have hr : r = some z := Result.ok_injective (eq.symm.trans h)
  subst r
  by_cases hz : b.val = 0
  · simp [floorSpec, hz] at spec
  · have he : z.val = a.val / b.val := by simpa [floorSpec, hz] using spec
    rw [he]
    exact ⟨hz, floor_rational _ _ (Nat.pos_of_ne_zero hz)⟩

end LeanDeFi
