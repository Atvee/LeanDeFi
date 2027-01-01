import LeanDeFi.Specifications.Ledger

namespace LeanDeFi

/-- Only the selected holder may change. The locked LP unit has no index. -/
inductive Posting where
  | unknown
  | insufficient
  | capacity
  | recorded (balances : List Nat)

/-- Exact natural amounts with a bound on the new balance. The account check
    happens after the underlying financial operation has been accepted. -/
def postSpec (xs : List Nat) (who quantity : Nat) (mint : Bool) : Posting :=
  match xs[who]? with
  | none => .unknown
  | some old =>
    if mint then
      if old + quantity ≤ limit then .recorded (xs.set who (old + quantity))
      else .capacity
    else if quantity ≤ old then .recorded (xs.set who (old - quantity))
    else .insufficient

def Reconciles (balances : List Nat) (locked supply : Nat) : Prop :=
  balances.sum + locked = supply

end LeanDeFi
