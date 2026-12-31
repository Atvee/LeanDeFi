import LeanDeFi.Refinement.Ledger

open Aeneas Aeneas.Std Result

namespace LeanDeFi

abbrev Accounts := U64 × U64

def view (s : Accounts) : Nat × Nat := (s.1.val, s.2.val)

/-- Aeneas must return normally. None is allowed exactly at the specified boundary. -/
theorem transfer_refines (a b n : U64) :
    ∃ r, Ledger.transfer a b n = ok r ∧
      r.map view = moveSpec (a.val, b.val) n.val := by
  obtain ⟨x, hx, dx⟩ := debit_refines a n
  obtain ⟨y, hy, cy⟩ := credit_refines b n
  have eq : moveSpec (a.val, b.val) n.val =
      (debitSpec a.val n.val).bind (fun l =>
        (creditSpec b.val n.val).map (fun r => (l, r))) := by
    by_cases low : n.val ≤ a.val <;> by_cases high : b.val + n.val ≤ limit <;>
      simp [moveSpec, debitSpec, creditSpec, fit, low, high]
  rw [eq, ← dx, ← cy]
  cases x <;> cases y <;> simp [Ledger.transfer, hx, hy, view]

/-- Rejection is atomic. There is no transition on an outer execution failure. -/
def Step (s : Accounts) (n : U64) (t : Accounts) : Prop :=
  ∃ r, Ledger.transfer s.1 s.2 n = ok r ∧ t = r.getD s

/-- Each valid pair has a successor, including when a request is rejected. -/
theorem step_total (s : Accounts) (n : U64) : ∃ t, Step s n t := by
  obtain ⟨r, h, _⟩ := transfer_refines s.1 s.2 n
  exact ⟨r.getD s, r, h, rfl⟩

theorem step_refines {s t : Accounts} {n : U64} (h : Step s n t) :
    view t = post (view s) n.val := by
  obtain ⟨r, er, rfl⟩ := h
  obtain ⟨z, ez, hz⟩ := transfer_refines s.1 s.2 n
  have e : z = r := Result.ok_injective (ez.symm.trans er)
  subst z
  unfold post
  change view (r.getD s) = (moveSpec (s.1.val, s.2.val) n.val).getD (view s)
  rw [← hz]
  cases r <;> rfl

/-- Finite traces use the generated function at every step. -/
inductive Trace : Accounts → List U64 → Accounts → Prop
  | nil (s) : Trace s [] s
  | cons {s m t n ns} : Step s n m → Trace m ns t → Trace s (n :: ns) t

/-- Total issuance and representability are preserved across the whole trace. -/
theorem trace_valid {s t : Accounts} {ns : List U64} {issued : Nat}
    (h : Trace s ns t) (init : Valid issued (view s)) : Valid issued (view t) := by
  induction h with
  | nil => exact init
  | cons step _ ih =>
    apply ih
    rw [step_refines step]
    exact post_valid init _

end LeanDeFi
