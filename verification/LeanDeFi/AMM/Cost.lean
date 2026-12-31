import LeanDeFi.AMM.Refinement
import LeanDeFi.Specifications.Cost

open Aeneas Aeneas.Std Result

namespace LeanDeFi

def Priced (p : Result Ledger.Cost) : Price → Prop
  | .invalid => p = ok .Invalid
  | .capacity => p = ok .Capacity
  | .slippage => p = ok .Slippage
  | .gross n => ∃ g : U64, p = ok (.Gross g) ∧ g.val = n

/-- Specialize the total multiply-divide contract to a known positive denominator. -/
theorem divide_up (a b d : U64) (hd : 0 < d.val) :
    Delivers (Ledger.mul_div a b d .Up) (bounded (roundUp (a.val * b.val) d.val)) := by
  have h := mul_div_refines a b d .Up
  rw [mulDivSpec, ite_eq_right (Nat.ne_of_gt hd)] at h
  exact h

/-- An intermediate overflow implies a final overflow. The maximum applies
    only to representable prices, before the caller checks reserve space. -/
theorem exact_cost_refines (x y w f m : U64) :
    Priced (Ledger.exact_cost x y w f m) (costSpec x.val y.val w.val f.val m.val) := by
  unfold Ledger.exact_cost costSpec
  have hz : w = 0#u64 ↔ w.val = 0 := UScalar.eq_equiv w (0#u64)
  by_cases zero : w.val = 0
  · rw [ite_eq_left (hz.mpr zero), ite_eq_left zero]
    rfl
  rw [ite_eq_right (mt hz.mp zero), ite_eq_right zero]
  by_cases exhausted : y.val ≤ w.val
  · rw [ite_eq_left (show w ≥ y from exhausted), ite_eq_left exhausted]
    rfl
  rw [ite_eq_right (show ¬ w ≥ y from exhausted), ite_eq_right exhausted]
  by_cases high : 10000 ≤ f.val
  · rw [ite_eq_left (show f ≥ 10000#u64 from high), ite_eq_left high]
    rfl
  rw [ite_eq_right (show ¬ f ≥ 10000#u64 from high), ite_eq_right high]
  have hd := debit_refines y w
  rw [debitSpec, ite_eq_left (by omega : w.val ≤ y.val)] at hd
  obtain ⟨left, hl, el⟩ := accepted hd
  have hf := debit_refines 10000#u64 f
  change Refines _ (debitSpec 10000 f.val) at hf
  rw [debitSpec, ite_eq_left (by omega : f.val ≤ 10000)] at hf
  obtain ⟨factor, hfac, ef⟩ := accepted hf
  have hn := divide_up x w left (by omega)
  rw [el] at hn
  let n := roundUp (x.val * w.val) (y.val - w.val)
  let g := roundUp (n * 10000) (10000 - f.val)
  have covers : n ≤ g := gross_covers_net n f.val (by omega)
  change Delivers _ (bounded n) at hn
  unfold checkSpend
  change Priced _ (if g ≤ limit then (if m.val < g then .slippage else .gross g) else .capacity)
  by_cases fits : n ≤ limit
  · rw [bounded, ite_eq_left fits] at hn
    obtain ⟨net, hnet, en⟩ := hn
    have hg := divide_up net 10000#u64 factor (by omega)
    rw [ef, en] at hg
    change Delivers _ (bounded g) at hg
    by_cases representable : g ≤ limit
    · rw [bounded, ite_eq_left representable] at hg
      obtain ⟨gross, hgr, eg⟩ := hg
      simp only [hl, hfac, hnet, hgr, Aeneas.Std.bind_ok, ite_eq_left representable]
      by_cases slip : m.val < g
      · have h : gross > m := by change m.val < gross.val; omega
        rw [ite_eq_left h, ite_eq_left slip]
        rfl
      · have h : ¬ gross > m := by change ¬ m.val < gross.val; omega
        rw [ite_eq_right h, ite_eq_right slip]
        exact ⟨gross, rfl, eg⟩
    · rw [bounded, ite_eq_right representable] at hg
      change Ledger.mul_div net 10000#u64 factor .Up = ok (.Err .Overflow) at hg
      rw [ite_eq_right representable]
      simp only [hl, hfac, hnet, hg, Aeneas.Std.bind_ok]
      rfl
  · rw [bounded, ite_eq_right fits] at hn
    change Ledger.mul_div x w left .Up = ok (.Err .Overflow) at hn
    rw [ite_eq_right (by omega : ¬ g ≤ limit)]
    simp only [hl, hfac, hn, Aeneas.Std.bind_ok]
    rfl

/-- A returned gross price is the least natural input attaining the target.
    Settlement can still reject an input reserve that lacks room for the order. -/
theorem exact_cost_minimal (x y w f m g : U64) (hx : 0 < x.val)
    (hw : 0 < w.val) (hy : w.val < y.val) (hf : f.val < 10000)
    (run : Ledger.exact_cost x y w f m = ok (.Gross g)) :
    g.val ≤ m.val ∧ ∀ n : Nat, g.val ≤ n ↔
      w.val ≤ quote x.val y.val (netInput n f.val) := by
  have h := exact_cost_refines x y w f m
  rw [costSpec, ite_eq_right (Nat.ne_of_gt hw), ite_eq_right (Nat.not_le.mpr hy),
    ite_eq_right (Nat.not_le.mpr hf), checkSpend] at h
  split at h
  · split at h
    · change Ledger.exact_cost x y w f m = ok .Slippage at h
      cases Result.ok_injective (h.symm.trans run)
    · obtain ⟨v, hv, ev⟩ := h
      have eq := Result.ok_injective (hv.symm.trans run)
      cases eq
      rw [ev]
      exact ⟨by omega, fun n => inverse_quote_iff _ _ n _ _ hx hf hy⟩
  · change Ledger.exact_cost x y w f m = ok .Capacity at h
    cases Result.ok_injective (h.symm.trans run)

end LeanDeFi
