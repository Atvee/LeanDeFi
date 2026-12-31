import LeanDeFi.AMM.Refinement
import Mathlib.Logic.Relation

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- An oriented pool uses the input reserve first. Both reserves fit the cap. -/
def Live (p : Accounts) : Prop :=
  0 < p.1.val ∧ 0 < p.2.val ∧ p.1.val ≤ 4294967295 ∧ p.2.val ≤ 4294967295

def invariantK (p : Accounts) : Nat := p.1.val * p.2.val

/-- A successful exact-input arithmetic step with an explicit admission policy.
    Reversing direction only exchanges the two coordinates. -/
inductive PoolStep : Accounts → Accounts → Prop
  | fill {p q : Accounts} (g e : U64)
      (he : e.val ≤ g.val) (cap : p.1.val + g.val ≤ 4294967295)
      (result : Ledger.swap_core p.1 p.2 g e = ok (some q)) : PoolStep p q
  | reverse (p : Accounts) : PoolStep p (p.2, p.1)
  | reject (p : Accounts) : PoolStep p p

theorem pool_step_valid {p q : Accounts} (h : PoolStep p q) (hp : Live p) :
    Live q ∧ invariantK p ≤ invariantK q := by
  cases h with
  | reject => exact ⟨hp, le_rfl⟩
  | reverse =>
    rcases hp with ⟨ha, hb, hc, hd⟩
    exact ⟨⟨hb, ha, hd, hc⟩, le_of_eq (Nat.mul_comm _ _)⟩
  | @fill p q g e he cap result =>
    rcases hp with ⟨hx, hy, _, cy⟩
    have cm : p.2.val * e.val ≤ limit := by
      apply le_trans (Nat.mul_le_mul cy (by omega : e.val ≤ 4294967295))
      decide
    have ca : p.1.val + g.val ≤ limit := by unfold limit; omega
    obtain ⟨a, b, eq, ea, eb, ha, hb, hk⟩ :=
      swap_core_refines p.1 p.2 g e hx hy he ca cm
    have same : q = (a, b) := Option.some.inj (Result.ok_injective (result.symm.trans eq))
    subst q
    exact ⟨⟨ha, hb, le_trans (le_of_eq ea) cap, le_trans (le_of_eq eb) (le_trans (Nat.sub_le _ _) cy)⟩, hk⟩

/-- LP additions and removals deliberately do not belong to this closure. -/
theorem pool_history {p q : Accounts} (history : Relation.ReflTransGen PoolStep p q)
    (hp : Live p) : Live q ∧ invariantK p ≤ invariantK q := by
  induction history with
  | refl => exact ⟨hp, le_rfl⟩
  | tail _ step ih =>
    obtain ⟨live, mono⟩ := pool_step_valid step ih.1
    exact ⟨live, le_trans ih.2 mono⟩

end LeanDeFi
