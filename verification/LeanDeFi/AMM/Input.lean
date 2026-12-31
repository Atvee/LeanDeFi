import LeanDeFi.AMM.Refinement
import LeanDeFi.Specifications.Swap

open Aeneas Aeneas.Std Result

namespace LeanDeFi

def readSwap : Ledger.Swap → Answer
  | .Invalid => .invalid
  | .Capacity => .capacity
  | .Dust => .dust
  | .Slippage => .slippage
  | .Filled x y o p => .filled x.val y.val o.val p.val

/-- Existence rules out a panic or divergence, including on financial errors. -/
def Responds (p : Result Ledger.Swap) (expected : Answer) : Prop :=
  ∃ s, p = ok s ∧ readSwap s = expected

theorem effective_refines (g f : U64) (hf : f.val < 10000) :
    ∃ factor net : U64, Ledger.debit 10000#u64 f = ok (some factor) ∧
      Ledger.bps g factor .Down = ok (.Ok net) ∧ net.val = netInput g.val f.val := by
  have hd := debit_refines 10000#u64 f
  change Refines _ (debitSpec 10000 f.val) at hd
  rw [debitSpec, ite_eq_left (by omega : f.val ≤ 10000)] at hd
  obtain ⟨factor, hfactor, ef⟩ := accepted hd
  have hn := bps_refines g factor .Down
  rw [rateSpec, ef, ite_eq_right (by omega : ¬ 10000 < 10000 - f.val),
    mulDivSpec, ite_eq_right (by decide : (10000 : Nat) ≠ 0)] at hn
  change Delivers _ (bounded (netInput g.val f.val)) at hn
  have hg : g.val < 2^64 := g.hBounds
  have fits := le_trans (net_le g.val f.val) (show g.val ≤ limit by unfold limit; omega)
  rw [bounded, ite_eq_left fits] at hn
  obtain ⟨net, hnet, en⟩ := hn
  exact ⟨factor, net, hfactor, hnet, en⟩

theorem refused {p : Result (Option U64)} (h : Refines p none) : p = ok none := by
  obtain ⟨r, er, hr⟩ := h
  cases r with
  | none => exact er
  | some _ => simp at hr

/-- Dust precedes the minimum-output comparison, and equality at the limit succeeds. -/
theorem settle_fill_refines (a b o p m : U64) (x y g : Nat)
    (ea : a.val = x + g) (eb : b.val = y - o.val) :
    Responds (Ledger.settle_fill a b o p m) (decideFill x y g o.val p.val m.val) := by
  have hz : o = 0#u64 ↔ o.val = 0 := UScalar.eq_equiv o (0#u64)
  unfold Ledger.settle_fill decideFill
  by_cases zero : o.val = 0
  · rw [ite_eq_left (hz.mpr zero), ite_eq_left zero]
    exact ⟨.Dust, rfl, rfl⟩
  rw [ite_eq_right (mt hz.mp zero), ite_eq_right zero]
  by_cases low : o.val < m.val
  · rw [ite_eq_left (show o < m from low), ite_eq_left low]
    exact ⟨.Slippage, rfl, rfl⟩
  rw [ite_eq_right (show ¬ o < m from low), ite_eq_right low]
  exact ⟨.Filled a b o p, rfl, by simp only [readSwap, ea, eb]⟩

/-- All fee rates, gross inputs and minimums are covered for positive oriented reserves. -/
theorem swap_input_refines (x y g f m : U64) (hx : 0 < x.val) (hy : 0 < y.val) :
    Responds (Ledger.swap_input x y g f m) (inputSpec x.val y.val g.val f.val m.val) := by
  unfold Ledger.swap_input inputSpec
  by_cases bad : 10000 ≤ f.val
  · rw [ite_eq_left (show f ≥ 10000#u64 from bad), ite_eq_left bad]
    exact ⟨.Invalid, rfl, rfl⟩
  rw [ite_eq_right (show ¬ f ≥ 10000#u64 from bad), ite_eq_right bad]
  have hc := credit_refines x g
  obtain ⟨factor, net, hf, hn, en⟩ := effective_refines g f (by omega)
  by_cases cap : x.val + g.val ≤ limit
  · rw [ite_eq_left cap]
    rw [creditSpec, fit, ite_eq_left cap] at hc
    obtain ⟨sum, hs, _⟩ := accepted hc
    have he : net.val ≤ g.val := by rw [en]; exact net_le _ _
    obtain ⟨a, b, hr, ea, eb, _, _, _⟩ := swap_core_refines x y g net hx hy he cap
    have hq := quote_lt x.val y.val net.val hx hy
    have ho := debit_refines y b
    rw [debitSpec, ite_eq_left (by omega : b.val ≤ y.val)] at ho
    obtain ⟨out, hout, eo⟩ := accepted ho
    have hp := debit_refines g net
    rw [debitSpec, ite_eq_left he] at hp
    obtain ⟨paid, hpaid, ep⟩ := accepted hp
    have h := settle_fill_refines a b out paid m x.val y.val g.val ea (by omega)
    have eq : out.val = quote x.val y.val net.val := by omega
    rw [eq, ep, en] at h
    simpa [hs, hf, hn, hr, hout, hpaid] using h
  · rw [creditSpec, fit, ite_eq_right cap] at hc
    rw [ite_eq_right cap]
    exact ⟨.Capacity, by simp [refused hc, hf], rfl⟩

end LeanDeFi
