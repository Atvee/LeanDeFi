import LeanDeFi.Specifications.Ledger

namespace LeanDeFi

/-- Atomic commit. Rejection leaves both accounts unchanged. -/
def post (s : Nat × Nat) (n : Nat) := (moveSpec s n).getD s

/-- The representation bound is per account. Total issuance can exceed 2^64-1. -/
theorem post_valid {s : Nat × Nat} {issued : Nat} (h : Valid issued s) (n : Nat) :
    Valid issued (post s n) := by
  unfold post moveSpec
  split
  · rcases h with ⟨hs, hl, hr⟩
    change Valid issued (s.1 - n, s.2 + n)
    unfold Valid
    dsimp
    omega
  · exact h

/-- Both explicit rejection reasons are exact, including a one-unit excess. -/
theorem rejected_iff (s : Nat × Nat) (n : Nat) :
    moveSpec s n = none ↔ s.1 < n ∨ limit < s.2 + n := by
  unfold moveSpec
  split <;> simp_all <;> omega

/-- Left fold makes a rejected request a no-op. -/
theorem history_valid {issued : Nat} (ns : List Nat) {s : Nat × Nat}
    (h : Valid issued s) : Valid issued (ns.foldl post s) := by
  induction ns generalizing s with
  | nil => exact h
  | cons n ns ih => exact ih (post_valid h n)

end LeanDeFi
