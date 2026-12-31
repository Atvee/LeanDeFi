import LeanDeFi.AMM.Model
import LeanDeFi.Specifications.Ledger

namespace LeanDeFi

/-- Oriented reserve order. A rejection carries no proposed replacement state. -/
inductive Answer where
  | invalid
  | capacity
  | dust
  | slippage
  | filled (x y output fee : Nat)
  deriving DecidableEq

def decideFill (x y g out paid minimum : Nat) : Answer :=
  if out = 0 then .dust
  else if out < minimum then .slippage
  else .filled (x + g) (y - out) out paid

/-- Exact input with fee in basis points. The caller supplies positive reserves.
    Test capacity before pricing. Zero output takes precedence over slippage. -/
def inputSpec (x y g f minimum : Nat) : Answer :=
  if 10000 ≤ f then .invalid
  else if x + g ≤ limit then
    let e := netInput g f
    decideFill x y g (quote x y e) (g - e) minimum
  else .capacity

/-- Invert a successful receipt to recover the admission conditions and every field. -/
theorem input_filled {x y g f m a b o p : Nat}
    (h : inputSpec x y g f m = .filled a b o p) :
    f < 10000 ∧ x + g ≤ limit ∧ 0 < o ∧ m ≤ o ∧
      a = x + g ∧ b = y - quote x y (netInput g f) ∧
      o = quote x y (netInput g f) ∧ p = g - netInput g f := by
  unfold inputSpec at h
  split at h
  · contradiction
  · split at h
    · simp only [decideFill] at h
      split at h
      · contradiction
      · split at h
        · contradiction
        · cases h
          exact ⟨by omega, by assumption, by omega, by omega, rfl, rfl, rfl, rfl⟩
    · contradiction

end LeanDeFi
