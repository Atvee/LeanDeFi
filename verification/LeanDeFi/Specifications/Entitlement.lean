import LeanDeFi.Specifications.Vault

namespace LeanDeFi

/-- Simultaneous claim in whole asset units. With no supply, no holder
    has a claim. Natural division by zero returns zero in Lean. -/
def entitlement (a s h : Nat) : Nat := h * a / s

/-- This decision is for a known, funded-in-shares slot (h ≤ s).
    A zero asset claim has no payable leg. -/
def exitSpec (a s h : Nat) : VaultResult :=
  let p := entitlement a s h
  if p = 0 then .dust else .changed (a - p) (s - h) p h

/-- Quote every holder against the same totals, without committing exits. -/
def quotedSum (a s : Nat) (xs : List Nat) : Nat :=
  (xs.map (entitlement a s)).sum

def activeCount (xs : List Nat) : Nat :=
  (xs.filter (fun n => n != 0)).length

end LeanDeFi
