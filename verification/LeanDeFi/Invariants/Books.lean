import LeanDeFi.Refinement.Books

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- A public success fixes both the aggregate result and the entire account list. -/
theorem placed_success {N : Usize} {α : Type} {run : Result (Reply α)}
    {pack : Slots N → α} {spec : Posting} {v : α}
    (h : Places run pack spec) (hr : run = ok (.Ok v)) :
    ∃ out, pack out = v ∧ spec = .recorded (claims out) := by
  cases spec with
  | unknown | insufficient | capacity =>
    simp only [Places, hr] at h
    cases Result.ok_injective h
  | recorded ys =>
    obtain ⟨out, ho, eq⟩ := h
    have same := Result.ok_injective (ho.symm.trans hr)
    cases same
    exact ⟨out, rfl, by rw [eq]⟩

theorem initial_pool_balanced {N : Usize} {x y f : U64} {who : Usize} {b : LPBook N}
    (hr : Ledger.positions.open_pool N x y f who = ok (.Ok b)) : BalancedPool b := by
  have h := open_pool_refines N x y f who
  split at h
  · cases Result.ok_injective (h.symm.trans hr)
  next valid =>
    obtain ⟨out, rfl, recorded⟩ := placed_success h.2 hr
    refine ⟨h.1, ?_⟩
    have init : Reconciles (List.replicate N.val 0) 1 1 := by
      simp [Reconciles]
    exact post_reconciles init recorded (show x.val = 1 + (x.val - 1) by omega)

theorem initial_vault_balanced {N : Usize} {b : VBook N}
    (hr : Ledger.positions.open_vault N = ok b) : BalancedVault b := by
  obtain ⟨z, hz, a, s, bs⟩ := open_vault_refines N
  have same := Result.ok_injective (hz.symm.trans hr)
  subst z
  simp [BalancedVault, VaultValid, Reconciles, a, s, bs]

def flowAfter {α : Type} (before : α) : Flow α → α
  | .Err _ => before
  | .Ok (after, _, _) => after

def tradeAfter {N : Usize} (before : LPBook N) : Exchange N → LPBook N
  | .Err _ => before
  | .Ok (after, _, _, _) => after

def donationAfter {N : Usize} (before : VBook N) : Reply (VBook N) → VBook N
  | .Err _ => before
  | .Ok after => after

/-- Incoming and outgoing vault actions reconcile on exactly the rounded share
    flow returned by the underlying call. No equality of asset/share units is assumed. -/
theorem transact_balanced {N : Usize} {b : VBook N} {who : Usize} {a : Ledger.Action}
    {r : Flow (VBook N)} (hb : BalancedVault b)
    (hr : Ledger.positions.transact b who a = ok r) : BalancedVault (flowAfter b r) := by
  cases r with
  | Err _ => exact hb
  | Ok data =>
    obtain ⟨q, x, y⟩ := data
    obtain ⟨raw, call, h⟩ := transact_refines b who a
    cases raw with
    | Err e =>
      simp only [RoutesVault, hr] at h
      cases Result.ok_injective h
    | Ok c =>
      obtain ⟨good, _, _, delta⟩ := change_conserves call
      simp only [RoutesVault] at h
      obtain ⟨out, eq, recorded⟩ := placed_success h hr
      cases eq
      refine ⟨good, ?_⟩
      apply post_reconciles hb.2 recorded
      change if increases (request a) then
        c.next.shares.val = b.state.shares.val + c.shares.val
        else b.state.shares.val = c.next.shares.val + c.shares.val
      split
      next h => rw [ite_eq_left h] at delta; exact delta.2
      next h => rw [ite_eq_right h] at delta; exact delta.2

theorem donation_balanced {N : Usize} {b : VBook N} {n : U64} {r : Reply (VBook N)}
    (hb : BalancedVault b) (hr : Ledger.positions.donate b n = ok r) :
    BalancedVault (donationAfter b r) ∧ (donationAfter b r).balances = b.balances := by
  cases r with
  | Err _ => exact ⟨hb, rfl⟩
  | Ok q =>
    have h := donate_refines b n
    rw [hr] at h
    split_ifs at h
    all_goals try cases Result.ok_injective h
    obtain ⟨a, ha, ea⟩ := h
    have eq := Result.ok_injective ha
    cases eq
    refine ⟨⟨?_, hb.2⟩, rfl⟩
    change a.val = 0 ↔ b.state.shares.val = 0
    omega

inductive OwnedVaultStep {N : Usize} : VBook N → VBook N → Prop
  | transact {b who a r} (h : Ledger.positions.transact b who a = ok r) :
      OwnedVaultStep b (flowAfter b r)
  | donate {b n r} (h : Ledger.positions.donate b n = ok r) :
      OwnedVaultStep b (donationAfter b r)

theorem owned_vault_history {N : Usize} {b q : VBook N}
    (path : Relation.ReflTransGen OwnedVaultStep b q) (hb : BalancedVault b) :
    BalancedVault q := by
  induction path with
  | refl => exact hb
  | tail _ step ih =>
    cases step with
    | transact h => exact transact_balanced ih h
    | donate h => exact (donation_balanced ih h).1

end LeanDeFi
