import LeanDeFi.AMM.Input
import Mathlib.Logic.Relation

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- An oriented pool uses the input reserve first. Both reserves fit the cap. -/
def Live (p : Accounts) : Prop :=
  0 < p.1.val ∧ 0 < p.2.val ∧ p.1.val ≤ limit ∧ p.2.val ≤ limit

def invariantK (p : Accounts) : Nat := p.1.val * p.2.val

/-- A successful exact-input arithmetic step with an explicit admission policy.
    Reversing direction only exchanges the two coordinates. -/
inductive PoolStep : Accounts → Accounts → Prop
  | fill {p q : Accounts} (g e : U64)
      (he : e.val ≤ g.val) (cap : p.1.val + g.val ≤ limit)
      (result : Ledger.swap_core p.1 p.2 g e = ok (some q)) : PoolStep p q
  | reverse (p : Accounts) : PoolStep p (p.2, p.1)
  | reject (p : Accounts) : PoolStep p p

/-- A rejected proposal has no state to commit. -/
def commitSwap (p : Accounts) : Ledger.Swap → Accounts
  | .Filled a b _ _ => (a, b)
  | _ => p

/-- Every evaluated request, even a refusal, belongs to the history relation. -/
theorem input_step {p : Accounts} (g f m : U64) (s : Ledger.Swap)
    (hp : Live p) (result : Ledger.swap_input p.1 p.2 g f m = ok s) :
    PoolStep p (commitSwap p s) := by
  obtain ⟨t, ht, spec⟩ := swap_input_refines p.1 p.2 g f m hp.1 hp.2.1
  have same : t = s := Result.ok_injective (ht.symm.trans result)
  subst t
  cases s with
  | Invalid | Capacity | Dust | Slippage => exact .reject p
  | Filled a b o paid =>
    simp only [readSwap] at spec
    obtain ⟨hf, cap, _, _, ea, eb, _, _⟩ := input_filled spec.symm
    obtain ⟨_, net, _, _, en⟩ := effective_refines g f hf
    have he : net.val ≤ g.val := by rw [en]; exact net_le _ _
    obtain ⟨u, v, eq, eu, ev, _, _, _⟩ :=
      swap_core_refines p.1 p.2 g net hp.1 hp.2.1 he cap
    rw [en] at ev
    have ua : u = a := (UScalar.eq_equiv u a).mpr (eu.trans ea.symm)
    have vb : v = b := (UScalar.eq_equiv v b).mpr (ev.trans eb.symm)
    rw [ua, vb] at eq
    exact PoolStep.fill g net he cap eq

theorem pool_step_valid {p q : Accounts} (h : PoolStep p q) (hp : Live p) :
    Live q ∧ invariantK p ≤ invariantK q := by
  cases h with
  | reject => exact ⟨hp, le_rfl⟩
  | reverse =>
    rcases hp with ⟨ha, hb, hc, hd⟩
    exact ⟨⟨hb, ha, hd, hc⟩, le_of_eq (Nat.mul_comm _ _)⟩
  | @fill q g e he cap result =>
    rcases hp with ⟨hx, hy, _, cy⟩
    obtain ⟨a, b, eq, ea, eb, ha, hb, hk⟩ :=
      swap_core_refines p.1 p.2 g e hx hy he cap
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
