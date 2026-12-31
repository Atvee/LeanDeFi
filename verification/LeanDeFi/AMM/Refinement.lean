import LeanDeFi.Refinement.Transfer
import LeanDeFi.AMM.Model
import LeanDeFi.Refinement.Wide

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- Recover the concrete register whose abstraction is the specified natural. -/
theorem accepted {p : Result (Option U64)} {n : Nat} (h : Refines p (some n)) :
    ∃ a : U64, p = ok (some a) ∧ a.val = n := by
  obtain ⟨r, e, hr⟩ := h
  cases r with
  | none => simp at hr
  | some a => exact ⟨a, e, by simpa using hr⟩

/-- The executed reserve update is exact for fees supplied as effective units.
    Only the reserve sum needs a capacity assumption. The product uses 128 bits. -/
theorem swap_core_refines (x y g e : U64)
    (hx : 0 < x.val) (hy : 0 < y.val) (he : e.val ≤ g.val)
    (hg : x.val + g.val ≤ limit) :
    ∃ a b : U64, Ledger.swap_core x y g e = ok (some (a, b)) ∧
      a.val = x.val + g.val ∧ b.val = y.val - quote x.val y.val e.val ∧
      0 < a.val ∧ 0 < b.val ∧ x.val * y.val ≤ a.val * b.val := by
  have hd := credit_refines x e
  rw [creditSpec, fit, ite_eq_left (by omega : x.val + e.val ≤ limit)] at hd
  obtain ⟨den, hden, ed⟩ := accepted hd
  have hl := quote_lt x.val y.val e.val hx hy
  have hyb : y.val < 2^64 := y.hBounds
  have fits : quote x.val y.val e.val ≤ limit := by unfold limit; omega
  have hq := mul_div_refines y e den .Down
  rw [mulDivSpec, ed, ite_eq_right (by omega : x.val + e.val ≠ 0)] at hq
  change Delivers _ (bounded (quote x.val y.val e.val)) at hq
  rw [bounded, ite_eq_left fits] at hq
  obtain ⟨out, hout, eo⟩ := hq
  have hc := credit_refines x g
  rw [creditSpec, fit, ite_eq_left hg] at hc
  obtain ⟨a, ha, ea⟩ := accepted hc
  have hb := debit_refines y out
  rw [debitSpec, ite_eq_left (by omega : out.val ≤ y.val), eo] at hb
  obtain ⟨b, hsub, eb⟩ := accepted hb
  refine ⟨a, b, ?_, ea, eb, by omega, by omega, ?_⟩
  · simp [Ledger.swap_core, hden, hout, ha, hsub]
  · rw [ea, eb]
    exact product_nondecreasing _ _ _ _ hx hy he

end LeanDeFi
