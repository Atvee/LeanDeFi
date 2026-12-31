import LeanDeFi.AMM.Inverse
import LeanDeFi.Specifications.Ledger

namespace LeanDeFi

inductive Price where
  | invalid
  | capacity
  | slippage
  | gross (amount : Nat)

def checkSpend (g maximum : Nat) : Price :=
  if g ≤ limit then
    if maximum < g then .slippage else .gross g
  else .capacity

/-- Inversion prices a requested withdrawal, before checking reserve storage. -/
def costSpec (x y w f maximum : Nat) : Price :=
  if w = 0 then .invalid
  else if y ≤ w then .invalid
  else if 10000 ≤ f then .invalid
  else checkSpend (requiredGross x y f w) maximum

/-- A net amount too large to store cannot lead to a representable gross input. -/
theorem gross_covers_net (n f : Nat) (hf : f < 10000) :
    n ≤ roundUp (n * 10000) (10000 - f) := by
  have lo := (ceil_bounds (n * 10000) (10000 - f) (by omega)).1
  have hi := Nat.mul_le_mul_left (roundUp (n * 10000) (10000 - f)) (Nat.sub_le 10000 f)
  have h := le_trans lo hi
  omega

end LeanDeFi
