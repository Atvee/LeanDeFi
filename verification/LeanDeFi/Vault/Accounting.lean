import Mathlib.Tactic.Linarith
import LeanDeFi.Refinement.Transfer

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- Conversion uses a 1:1 rate only when loading the empty state. -/
def convertDown (n supply backing : Nat) : Nat :=
  if backing = 0 then n else n * supply / backing

theorem convert_empty (n : Nat) : convertDown n 0 0 = n := by
  simp [convertDown]

theorem convert_monotone (n m supply backing : Nat) (h : n ≤ m) :
    convertDown n supply backing ≤ convertDown m supply backing := by
  unfold convertDown
  split
  · exact h
  · exact monotone_floor _ _ _ (Nat.mul_le_mul_right supply h)

/-- A down-rounded deposit followed by a down-rounded redemption cannot profit
    without an intervening change in the backing or the supply. -/
theorem deposit_redeem_bound (a s n : Nat) (ha : 0 < a) (hs : 0 < s) :
    let m := convertDown n s a
    m * (a + n) / (s + m) ≤ n := by
  intro m
  have h : m * a ≤ n * s := by
    simpa [m, convertDown, Nat.ne_of_gt ha] using (floor_bounds (n * s) a ha).1
  have hprod : m * (a + n) ≤ n * (s + m) := by
    rw [Nat.mul_add, Nat.mul_add, Nat.mul_comm m n]
    exact Nat.add_le_add_right h _
  have hp : 0 < s + m := by omega
  exact le_trans (Nat.div_le_div_right hprod) (by rw [Nat.mul_div_cancel _ hp])

/-- Depositing a ceiling-proportional amount cannot dilute the old reserve
    per share. This inequality also applies to each leg of an LP mint. -/
theorem mint_no_dilution (a s m : Nat) (hs : 0 < s) :
    a * (s + m) ≤ (a + roundUp (a * m) s) * s := by
  rw [Nat.mul_add, Nat.add_mul]
  exact Nat.add_le_add_left (ceil_bounds (a * m) s hs).1 _

/-- Checked issue has an all-or-nothing overflow policy for both totals. -/
def issueSpec (a s u v : Nat) : Option (Nat × Nat) :=
  (creditSpec a u).bind fun x => (creditSpec s v).map fun y => (x, y)

theorem issue_refines (a s u v : U64) :
    ∃ r, Ledger.issue a s u v = ok r ∧ r.map view = issueSpec a.val s.val u.val v.val := by
  obtain ⟨x, hx, dx⟩ := credit_refines a u
  obtain ⟨y, hy, dy⟩ := credit_refines s v
  unfold issueSpec
  rw [← dx, ← dy]
  cases x <;> cases y <;> simp [Ledger.issue, hx, hy, view]

theorem issue_positive (a s u v x y : Nat) (hu : 0 < u) (hv : 0 < v)
    (h : issueSpec a s u v = some (x, y)) :
    x = a + u ∧ y = s + v ∧ 0 < x ∧ 0 < y := by
  unfold issueSpec creditSpec fit at h
  split_ifs at h <;> simp_all
  omega

/-- After a floor-rounded proportional payout the retained reserve per share
    cannot fall. Applies to both LP legs and to ordinary vault redemptions. -/
theorem burn_no_dilution (a s b : Nat) (hs : 0 < s) (hb : b < s) :
    a * (s - b) ≤ (a - a * b / s) * s := by
  have h := (floor_bounds (a * b) s hs).1
  have hq : a * b / s ≤ a := by
    have hm := Nat.mul_le_mul_left a (Nat.le_of_lt hb)
    exact le_trans (Nat.div_le_div_right hm) (by rw [Nat.mul_div_cancel _ hs])
  have es := Nat.sub_add_cancel (Nat.le_of_lt hb)
  have ea := Nat.sub_add_cancel hq
  nlinarith only [h, congrArg (fun n => a * n) es, congrArg (fun n => n * s) ea]

end LeanDeFi
