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
  · simp [Ledger.debit]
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
  · simp [Ledger.credit]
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
  · simp [Ledger.product]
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
  · simp [Ledger.quotient]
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

/-- Recover the concrete register whose abstraction is the specified natural. -/
theorem accepted {p : Result (Option U64)} {n : Nat} (h : Refines p (some n)) :
    ∃ a : U64, p = ok (some a) ∧ a.val = n := by
  obtain ⟨r, e, hr⟩ := h
  cases r with
  | none => simp at hr
  | some a => exact ⟨a, e, by simpa using hr⟩

theorem refused {p : Result (Option U64)} (h : Refines p none) : p = ok none := by
  obtain ⟨r, er, hr⟩ := h
  cases r with
  | none => exact er
  | some _ => simp at hr

/-- Paired reserve credits commit both legs iff both sums fit. -/
theorem issue_pair (x y dx dy : U64) :
    if x.val + dx.val ≤ limit ∧ y.val + dy.val ≤ limit then
      ∃ a b : U64, Ledger.issue x y dx dy = ok (some (a, b)) ∧
        a.val = x.val + dx.val ∧ b.val = y.val + dy.val
    else Ledger.issue x y dx dy = ok none := by
  have ex := credit_refines x dx
  have ey := credit_refines y dy
  unfold creditSpec fit at ex ey
  by_cases hx : x.val + dx.val ≤ limit
  · rw [ite_eq_left hx] at ex
    obtain ⟨a, ha, ea⟩ := accepted ex
    by_cases hy : y.val + dy.val ≤ limit
    · rw [ite_eq_left hy] at ey
      obtain ⟨b, hb, eb⟩ := accepted ey
      rw [ite_eq_left (And.intro hx hy)]
      exact ⟨a, b, by simp [Ledger.issue, ha, hb], ea, eb⟩
    · rw [ite_eq_right hy] at ey
      simp [hx, hy, Ledger.issue, ha, refused ey]
  · rw [ite_eq_right hx] at ex
    obtain ⟨r, hr, _⟩ := ey
    simp [hx, Ledger.issue, refused ex, hr]

end LeanDeFi
