import Mathlib.Data.Nat.Basic

/-!
Amounts are measured in indivisible units of a single asset. The specification
performs arithmetic in ℕ before applying the storage bound.
-/
namespace LeanDeFi

def limit : Nat := 18446744073709551615

def fit (n : Nat) : Option Nat := if n ≤ limit then some n else none

def creditSpec (a b : Nat) : Option Nat := fit (a + b)

def debitSpec (a b : Nat) : Option Nat :=
  if b ≤ a then some (a - b) else none

def productSpec (a b : Nat) : Option Nat := fit (a * b)

def floorSpec (a b : Nat) : Option Nat :=
  if b = 0 then none else some (a / b)

/-- An indivisible move. The source and destination are distinct accounts. -/
def moveSpec (s : Nat × Nat) (n : Nat) : Option (Nat × Nat) :=
  if n ≤ s.1 ∧ s.2 + n ≤ limit then some (s.1 - n, s.2 + n) else none

/-- A valid state accounts for the full issuance and fits both registers. -/
def Valid (issued : Nat) (s : Nat × Nat) : Prop :=
  s.1 + s.2 = issued ∧ s.1 ≤ limit ∧ s.2 ≤ limit

end LeanDeFi
