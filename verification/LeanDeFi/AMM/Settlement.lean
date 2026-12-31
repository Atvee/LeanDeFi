import LeanDeFi.Specifications.Settlement
import LeanDeFi.AMM.Cost
import LeanDeFi.AMM.Input

open Aeneas Aeneas.Std Result

namespace LeanDeFi

def readReceipt : Ledger.Receipt → Receipt
  | .Invalid => .invalid
  | .Capacity => .capacity
  | .Slippage => .slippage
  | .Dust => .dust
  | .Filled a b g o p => .filled a.val b.val g.val o.val p.val

def readOrder : Ledger.Order → Request
  | .Input g m => .input g.val m.val
  | .Output w m => .output w.val m.val

def reversed : Ledger.Side → Bool
  | .X => false
  | .Y => true

def Settles (program : Result Ledger.Receipt) (spec : Receipt) : Prop :=
  ∃ r, program = ok r ∧ readReceipt r = spec

/-- The independently rounded charge equals the complement of the net input. -/
theorem charge_refines (g f : U64) (hf : f.val < 10000) :
    ∃ paid : U64, Ledger.bps g f .Up = ok (.Ok paid) ∧
      paid.val = g.val - netInput g.val f.val := by
  have h := bps_refines g f .Up
  rw [rateSpec, ite_eq_right (by omega : ¬ 10000 < f.val),
    mulDivSpec, ite_eq_right (by decide : (10000 : Nat) ≠ 0)] at h
  change Delivers _ (bounded (roundUp (g.val * f.val) 10000)) at h
  have upper : g.val < 2^64 := g.hBounds
  have fit : g.val - netInput g.val f.val ≤ limit := by unfold limit; omega
  rw [fee_identity _ _ (by omega : f.val ≤ 10000), bounded, ite_eq_left fit] at h
  exact h

/-- Exact-output settlement includes price failures, storage failure and exact release. -/
theorem settle_output_refines (x y w f m : U64) :
    Settles (Ledger.settle_output x y w f m) (outputSpec x.val y.val w.val f.val m.val) := by
  have h := exact_cost_refines x y w f m
  unfold Ledger.settle_output outputSpec
  cases hc : costSpec x.val y.val w.val f.val m.val with
  | invalid =>
    rw [hc] at h
    change Ledger.exact_cost x y w f m = ok .Invalid at h
    exact ⟨.Invalid, by simp [h], rfl⟩
  | capacity =>
    rw [hc] at h
    change Ledger.exact_cost x y w f m = ok .Capacity at h
    exact ⟨.Capacity, by simp [h], rfl⟩
  | slippage =>
    rw [hc] at h
    change Ledger.exact_cost x y w f m = ok .Slippage at h
    exact ⟨.Slippage, by simp [h], rfl⟩
  | gross n =>
    rw [hc] at h
    obtain ⟨g, hg, eg⟩ := h
    obtain ⟨_, hy, hf, _, _⟩ := cost_fields hc
    obtain ⟨p, hp, ep⟩ := charge_refines g f hf
    have hd := debit_refines y w
    rw [debitSpec, ite_eq_left (Nat.le_of_lt hy)] at hd
    obtain ⟨b, hb, eb⟩ := accepted hd
    have ha := credit_refines x g
    rw [creditSpec, fit, eg] at ha
    by_cases cap : x.val + n ≤ limit
    · rw [ite_eq_left cap] at ha
      obtain ⟨a, hcredit, ea⟩ := accepted ha
      refine ⟨.Filled a b g w p, by simp [hg, hcredit, hb, hp], ?_⟩
      simp only [readReceipt, ea, eb, ep, eg, ite_eq_left cap]
    · rw [ite_eq_right cap] at ha
      exact ⟨.Capacity, by simp [hg, refused ha, hb, hp], by simp [cap, readReceipt]⟩

theorem execute_refines (x y f : U64) (q : Ledger.Order)
    (hx : 0 < x.val) (hy : 0 < y.val) :
    Settles (Ledger.execute x y f q) (executeSpec x.val y.val f.val (readOrder q)) := by
  cases q with
  | Output w m => exact settle_output_refines x y w f m
  | Input g m =>
    obtain ⟨s, hs, es⟩ := swap_input_refines x y g f m hx hy
    simp only [Ledger.execute, readOrder, executeSpec, hs, Aeneas.Std.bind_ok, ← es]
    cases s <;> exact ⟨_, rfl, rfl⟩

/-- Return the original reserve order for both sides, preserving every field
    of the fill and every distinct rejection. -/
theorem trade_refines (x y f : U64) (side : Ledger.Side) (q : Ledger.Order)
    (hx : 0 < x.val) (hy : 0 < y.val) :
    Settles (Ledger.trade x y f side q)
      (tradeSpec x.val y.val f.val (reversed side) (readOrder q)) := by
  cases side with
  | X => exact execute_refines x y f q hx hy
  | Y =>
    obtain ⟨r, hr, er⟩ := execute_refines y x f q hy hx
    simp only [Ledger.trade, tradeSpec, reversed, ↓reduceIte, hr, Aeneas.Std.bind_ok, ← er]
    cases r <;> exact ⟨_, rfl, rfl⟩

end LeanDeFi
