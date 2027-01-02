import LeanDeFi.Specifications.Ownership

namespace LeanDeFi

/-- A transfer is one atomic posting. Check the destination before spending,
    then credit the post-debit list, even when the two indices coincide. -/
def shareTransferSpec (xs : List Nat) (src dst n : Nat) : Posting :=
  if xs.length ≤ dst then .unknown
  else
    match postSpec xs src n false with
    | .recorded mid => postSpec mid dst n true
    | other => other

/-- Every index has an exact signed-flow equation, expressed without truncation.
    Applying both sides to a self-transfer cancels the amount. -/
def ShareEffects (xs ys : List Nat) (src dst n : Nat) : Prop :=
  xs.sum = ys.sum ∧
  (∃ old, xs[src]? = some old ∧ n ≤ old) ∧
  (∀ k, k ≠ src → k ≠ dst → ys[k]? = xs[k]?) ∧
  (if src = dst then ys = xs else
    (∃ a b, xs[src]? = some a ∧ ys[src]? = some b ∧ a = b + n) ∧
    (∃ a b, xs[dst]? = some a ∧ ys[dst]? = some b ∧ b = a + n))

end LeanDeFi
