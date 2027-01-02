import Lean
import LeanDeFi

open Lean Meta

/-- Inspect the elaborated type. A mention confined to a premise does not
    establish that the conclusion says anything about the generated operation. -/
def inspectContract (decl target : Name) : MetaM (Option Json) := do
  let .thmInfo info ← getConstInfo decl | throwError "{decl} is not a theorem"
  let .defnInfo _ ← getConstInfo target | throwError "{target} is not a definition"
  forallTelescope info.type fun args result => do
    unless (result.find? fun e => e.isConstOf target).isSome do
      return none
    let mut premises : Array String := #[]
    for arg in args do
      if ← isProof arg then
        let ty ← inferType arg
        premises := premises.push (toString (← ppExpr ty))
    return some (Json.mkObj [("theorem", toJson decl.toString),
      ("target", toJson target.toString), ("premises", toJson premises)])

def reportContract (decl target : Name) : MetaM Unit := do
  let some row ← inspectContract decl target
    | throwError "{target} absent from the conclusion of {decl}"
  IO.println ("Contract " ++ row.compress)

/-- Control for the auditor only. The generated symbol occurs in a premise
    and is irrelevant to the conclusion. This file is outside the library. -/
private theorem onlyInPremise (a b : Aeneas.Std.U64)
    (_h : Ledger.credit a b = Ledger.credit a b) : True := by trivial

run_meta do
  if (← inspectContract ``onlyInPremise ``Ledger.credit).isSome then
    throwError "Auditor accepted a mention confined to a premise"
  if (← inspectContract ``LeanDeFi.credit_refines ``Ledger.debit).isSome then
    throwError "Auditor accepted an unrelated generated operation"

-- The audit driver appends one reportContract invocation per registered refinement.
