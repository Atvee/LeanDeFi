import LeanDeFi.AMM.Mixed
import LeanDeFi.Vault.Accounting
import Mathlib.Tactic.Ring

namespace LeanDeFi

/-- The share supply includes the locked unit. -/
structure LPPoint where
  balances : Accounts
  supply : Nat

def Backed (p : LPPoint) : Prop :=
  Live p.balances ∧ 0 < p.supply ∧ p.supply ≤ limit

/-- Compare reserve products per squared share without any division. -/
def NoDilution (p q : LPPoint) : Prop :=
  invariantK p.balances * q.supply ^ 2 ≤ invariantK q.balances * p.supply ^ 2

/-- Orders use actual generated executions. LP changes are model transitions.
    Both external asset flows and the change in outstanding shares are explicit. -/
inductive LPEvent : LPPoint → LPPoint → Prop
  | order {p q : LPPoint} (fill : TradeStep p.balances q.balances)
      (fixed : q.supply = p.supply) : LPEvent p q
  | deposit {p q : LPPoint} (m dx dy : Nat) (hm : 0 < m)
      (s : q.supply = p.supply + m) (cap : q.supply ≤ limit)
      (cx : dx = roundUp (p.balances.1.val * m) p.supply)
      (cy : dy = roundUp (p.balances.2.val * m) p.supply)
      (x : q.balances.1.val = p.balances.1.val + dx)
      (y : q.balances.2.val = p.balances.2.val + dy) : LPEvent p q
  | withdraw {p q : LPPoint} (b dx dy : Nat) (hb : 0 < b) (locked : b < p.supply)
      (s : q.supply = p.supply - b)
      (cx : dx = p.balances.1.val * b / p.supply)
      (cy : dy = p.balances.2.val * b / p.supply)
      (paid : 0 < dx ∧ 0 < dy)
      (x : p.balances.1.val = q.balances.1.val + dx)
      (y : p.balances.2.val = q.balances.2.val + dy) : LPEvent p q

/-- Two per-leg backing inequalities imply both reserve positivity and
    nondecrease of the normalized product. -/
theorem legs_preserve {p q : LPPoint} (hp : Backed p)
    (hq : 0 < q.supply) (cap : q.supply ≤ limit)
    (x : p.balances.1.val * q.supply ≤ q.balances.1.val * p.supply)
    (y : p.balances.2.val * q.supply ≤ q.balances.2.val * p.supply) :
    Backed q ∧ NoDilution p q := by
  have xpos := lt_of_lt_of_le (Nat.mul_pos hp.1.1 hq) x
  have ypos := lt_of_lt_of_le (Nat.mul_pos hp.1.2.1 hq) y
  have xb : q.balances.1.val < 2^64 := q.balances.1.hBounds
  have yb : q.balances.2.val < 2^64 := q.balances.2.hBounds
  have xp : 0 < q.balances.1.val := by
    by_contra h
    rw [show q.balances.1.val = 0 by omega, zero_mul] at xpos
    omega
  have yp : 0 < q.balances.2.val := by
    by_contra h
    rw [show q.balances.2.val = 0 by omega, zero_mul] at ypos
    omega
  refine ⟨⟨⟨xp, yp,
    by unfold limit; omega, by unfold limit; omega⟩, hq, cap⟩, ?_⟩
  unfold NoDilution invariantK
  have prod := Nat.mul_le_mul x y
  calc
    _ = (p.balances.1.val * q.supply) * (p.balances.2.val * q.supply) := by ring
    _ ≤ (q.balances.1.val * p.supply) * (q.balances.2.val * p.supply) := prod
    _ = _ := by ring

theorem lp_event_valid {p q : LPPoint} (h : LPEvent p q) (hp : Backed p) :
    Backed q ∧ NoDilution p q := by
  have hs := hp.2.1
  have bound := hp.2.2
  cases h with
  | order fill fixed =>
    obtain ⟨live, hk⟩ := trade_step_valid fill hp.1
    refine ⟨⟨live, by omega, by omega⟩, ?_⟩
    unfold NoDilution
    rw [fixed]
    exact Nat.mul_le_mul_right _ hk
  | deposit m dx dy hm s cap cx cy x y =>
    apply legs_preserve hp (by omega) cap
    · rw [x, cx, s]
      exact mint_no_dilution _ _ _ hs
    · rw [y, cy, s]
      exact mint_no_dilution _ _ _ hs
  | withdraw b dx dy hb locked s cx cy _ x y =>
    apply legs_preserve hp (by omega) (by omega)
    · have hx : q.balances.1.val = p.balances.1.val - dx := by omega
      rw [hx, cx, s]
      exact burn_no_dilution _ _ _ hs locked
    · have hy : q.balances.2.val = p.balances.2.val - dy := by omega
      rw [hy, cy, s]
      exact burn_no_dilution _ _ _ hs locked

/-- Cancel the intermediate squared supply. Its positivity is essential. -/
theorem no_dilution_trans {p q r : LPPoint} (hq : 0 < q.supply)
    (h₁ : NoDilution p q) (h₂ : NoDilution q r) : NoDilution p r := by
  unfold NoDilution at h₁ h₂ ⊢
  have left := Nat.mul_le_mul_right (r.supply ^ 2) h₁
  have right := Nat.mul_le_mul_right (p.supply ^ 2) h₂
  apply Nat.le_of_mul_le_mul_right _ (pow_pos hq 2)
  calc
    _ = invariantK p.balances * q.supply ^ 2 * r.supply ^ 2 := by ring
    _ ≤ invariantK q.balances * p.supply ^ 2 * r.supply ^ 2 := left
    _ = invariantK q.balances * r.supply ^ 2 * p.supply ^ 2 := by ring
    _ ≤ invariantK r.balances * q.supply ^ 2 * p.supply ^ 2 := right
    _ = _ := by ring

theorem lp_history {p q : LPPoint} (path : Relation.ReflTransGen LPEvent p q)
    (hp : Backed p) : Backed q ∧ NoDilution p q := by
  induction path with
  | refl => exact ⟨hp, le_rfl⟩
  | tail _ step ih =>
    obtain ⟨live, mono⟩ := lp_event_valid step ih.1
    exact ⟨live, no_dilution_trans ih.1.2.1 ih.2 mono⟩

end LeanDeFi
