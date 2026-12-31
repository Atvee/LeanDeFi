import LeanDeFi.AMM.Model

namespace LeanDeFi

/-- In the natural-number model, round up before undoing the fee discount. -/
def requiredGross (x y f w : Nat) : Nat :=
  roundUp (roundUp (x * w) (y - w) * 10000) (10000 - f)

theorem roundUp_le_iff (n d k : Nat) (hd : 0 < d) :
    roundUp n d ≤ k ↔ n ≤ k * d := by
  obtain ⟨lo, hi⟩ := ceil_bounds n d hd
  constructor
  · exact fun h => le_trans lo (Nat.mul_le_mul_right d h)
  · intro hn
    by_contra h
    have hk := Nat.mul_le_mul_right d (show k + 1 ≤ roundUp n d by omega)
    rw [Nat.add_mul, Nat.one_mul] at hk
    omega

/-- Both upward roundings are necessary to attain the requested output. -/
theorem inverse_quote_iff (x y g f w : Nat) (hx : 0 < x)
    (hf : f < 10000) (hw : w < y) :
    requiredGross x y f w ≤ g ↔ w ≤ quote x y (netInput g f) := by
  unfold requiredGross
  rw [roundUp_le_iff _ _ _ (by omega : 0 < 10000 - f), ← Nat.le_div_iff_mul_le (by decide : 0 < 10000)]
  change roundUp (x * w) (y - w) ≤ netInput g f ↔ _
  rw [roundUp_le_iff _ _ _ (by omega : 0 < y - w), quote,
    Nat.le_div_iff_mul_le (by omega : 0 < x + netInput g f)]
  have eq := congrArg (fun n => netInput g f * n) (Nat.sub_add_cancel (Nat.le_of_lt hw))
  constructor <;> intro h <;> nlinarith only [h, eq]

/-- Existence of a feasible exact-output order under a spending limit and storage cap. -/
theorem inverse_feasible (x y f w maxIn cap : Nat) (hx : 0 < x)
    (hf : f < 10000) (hw : w < y) :
    (∃ g, g ≤ maxIn ∧ x + g ≤ cap ∧ w ≤ quote x y (netInput g f)) ↔
      requiredGross x y f w ≤ maxIn ∧ x + requiredGross x y f w ≤ cap := by
  constructor
  · rintro ⟨g, hmax, hcap, hout⟩
    have h := (inverse_quote_iff x y g f w hx hf hw).mpr hout
    omega
  · rintro ⟨hmax, hcap⟩
    exact ⟨_, hmax, hcap, (inverse_quote_iff _ _ _ _ _ hx hf hw).mp le_rfl⟩

end LeanDeFi
