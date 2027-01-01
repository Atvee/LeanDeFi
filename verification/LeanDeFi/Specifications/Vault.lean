import LeanDeFi.Specifications.Wide

namespace LeanDeFi

/-- Recorded amounts are unsigned magnitudes. The action determines their signs. -/
inductive VaultResult where
  | invalid
  | insufficient
  | dust
  | overflow
  | changed (assets shares assetFlow shareFlow : Nat)

inductive VaultRequest where
  | deposit (assets : Nat)
  | mint (shares : Nat)
  | withdraw (assets : Nat)
  | redeem (shares : Nat)

def vaultPrice (n num den : Nat) (up : Bool) : Option Nat :=
  if den = 0 then some n
  else fit (if up then roundUp (n * num) den else n * num / den)

def closeTotals (a s u v : Nat) : VaultResult :=
  if (a = 0 ↔ s = 0) then .changed a s u v else .invalid

/-- A legal change must transfer nonzero amounts and leave consistent totals. -/
def book (a s u v : Nat) (incoming : Bool) : VaultResult :=
  if u = 0 ∨ v = 0 then .dust
  else if incoming then
    if a + u ≤ limit ∧ s + v ≤ limit then closeTotals (a + u) (s + v) u v else .overflow
  else if u ≤ a ∧ v ≤ s then closeTotals (a - u) (s - v) u v else .insufficient

def pricedBook (a s : Nat) (u v : Option Nat) (incoming : Bool) : VaultResult :=
  match u, v with
  | some x, some y => book a s x y incoming
  | _, _ => .overflow

def vaultSpec (a s : Nat) : VaultRequest → VaultResult
  | .deposit u => pricedBook a s (some u) (vaultPrice u s a false) true
  | .mint v => pricedBook a s (vaultPrice v a s true) (some v) true
  | .withdraw u =>
    if a < u then .insufficient else pricedBook a s (some u) (vaultPrice u s a true) false
  | .redeem v =>
    if s < v then .insufficient else pricedBook a s (vaultPrice v a s false) (some v) false

end LeanDeFi
