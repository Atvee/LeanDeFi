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

end LeanDeFi
