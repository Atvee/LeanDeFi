import LeanDeFi.Refinement.Transfer
import LeanDeFi.AMM.Model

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
    Bounds cover every intermediate, including the unreduced numerator. -/
theorem swap_core_refines (x y g e : U64)
    (hx : 0 < x.val) (hy : 0 < y.val) (he : e.val ≤ g.val)
    (hg : x.val + g.val ≤ limit) (hp : y.val * e.val ≤ limit) :
    ∃ a b : U64, Ledger.swap_core x y g e = ok (some (a, b)) ∧
      a.val = x.val + g.val ∧ b.val = y.val - quote x.val y.val e.val ∧
      0 < a.val ∧ 0 < b.val ∧ x.val * y.val ≤ a.val * b.val := by
  have hd := credit_refines x e
  rw [creditSpec, fit, ite_eq_left (by omega : x.val + e.val ≤ limit)] at hd
  obtain ⟨den, hden, ed⟩ := accepted hd
  have hm := product_refines y e
  rw [productSpec, fit, ite_eq_left hp] at hm
  obtain ⟨num, hnum, en⟩ := accepted hm
  have hq := quotient_refines num den
  rw [floorSpec, ite_eq_right (by omega : den.val ≠ 0), ed, en] at hq
  obtain ⟨out, hout, eo⟩ := accepted hq
  change out.val = quote x.val y.val e.val at eo
  have hl := quote_lt x.val y.val e.val hx hy
  have hc := credit_refines x g
  rw [creditSpec, fit, ite_eq_left hg] at hc
  obtain ⟨a, ha, ea⟩ := accepted hc
  have hb := debit_refines y out
  rw [debitSpec, ite_eq_left (by omega : out.val ≤ y.val), eo] at hb
  obtain ⟨b, hsub, eb⟩ := accepted hb
  refine ⟨a, b, ?_, ea, eb, by omega, by omega, ?_⟩
  · simp [Ledger.swap_core, hden, hnum, hout, ha, hsub]
  · rw [ea, eb]
    exact product_nondecreasing _ _ _ _ hx hy he

end LeanDeFi
