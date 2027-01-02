import LeanDeFi.Vault.Backing
import LeanDeFi.Invariants.Books

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- Rate comparison by cross multiplication. Interpret as a comparison of
    fractions only when supplies at both endpoints are positive. -/
def BackingLE {N : Usize} (b q : VBook N) : Prop :=
  b.state.assets.val * q.state.shares.val ≤ q.state.assets.val * b.state.shares.val

/-- Every accepted donation strictly increases backing at fixed supply. -/
theorem donation_strict {N : Usize} {b q : VBook N} {n : U64}
    (hr : Ledger.positions.donate b n = ok (.Ok q)) :
    b.state.assets.val * q.state.shares.val < q.state.assets.val * b.state.shares.val := by
  have h := donate_refines b n
  rw [hr] at h
  split_ifs at h
  all_goals try cases Result.ok_injective h
  obtain ⟨a, ha, ea⟩ := h
  have eq := Result.ok_injective ha
  cases eq
  change b.state.assets.val * b.state.shares.val < a.val * b.state.shares.val
  exact Nat.mul_lt_mul_of_pos_right (by omega) (by omega)

/-- A holder-level rejection keeps the original rate even if the aggregate
    proposal was affordable. A success inherits the aggregate rounding sign. -/
theorem transact_backing {N : Usize} {b : VBook N} {who : Usize} {a : Ledger.Action}
    {r : Flow (VBook N)} (ha : 0 < b.state.assets.val) (hs : 0 < b.state.shares.val)
    (hr : Ledger.positions.transact b who a = ok r) : BackingLE b (flowAfter b r) := by
  cases r with
  | Err _ => exact le_rfl
  | Ok data =>
    obtain ⟨q, x, y⟩ := data
    obtain ⟨raw, call, h⟩ := transact_refines b who a
    cases raw with
    | Err e =>
      simp only [RoutesVault, hr] at h
      cases Result.ok_injective h
    | Ok c =>
      simp only [RoutesVault] at h
      obtain ⟨out, eq, _⟩ := placed_success h hr
      cases eq
      exact (change_spread ha hs call).1

theorem backing_step {N : Usize} {b q : VBook N} (hb : BalancedVault b)
    (hs : 0 < b.state.shares.val) (step : OwnedVaultStep b q) : BackingLE b q := by
  have valid := hb.1
  unfold VaultValid at valid
  cases step with
  | transact h => exact transact_backing (by omega) hs h
  | transfer h =>
    unfold BackingLE
    rw [(transfer_retains h).1]
  | @donate _ n r h =>
    cases r with
    | Err _ => exact le_rfl
    | Ok _ => exact Nat.le_of_lt (donation_strict h)

theorem backing_trans {N : Usize} {b q r : VBook N} (hq : 0 < q.state.shares.val)
    (h₁ : BackingLE b q) (h₂ : BackingLE q r) : BackingLE b r := by
  unfold BackingLE at h₁ h₂ ⊢
  apply Nat.le_of_mul_le_mul_right _ hq
  calc
    _ = b.state.assets.val * q.state.shares.val * r.state.shares.val := by ring
    _ ≤ q.state.assets.val * b.state.shares.val * r.state.shares.val :=
      Nat.mul_le_mul_right _ h₁
    _ = q.state.assets.val * r.state.shares.val * b.state.shares.val := by ring
    _ ≤ r.state.assets.val * q.state.shares.val * b.state.shares.val :=
      Nat.mul_le_mul_right _ h₂
    _ = _ := by ring

def LiveStep {N : Usize} (b q : VBook N) : Prop :=
  OwnedVaultStep b q ∧ 0 < q.state.shares.val

/-- An interval starts after initialization and ends before complete exit.
    It admits transfers, donations, every vault action and retained errors. -/
theorem live_history {N : Usize} {b q : VBook N}
    (path : Relation.ReflTransGen LiveStep b q) (hb : BalancedVault b)
    (hs : 0 < b.state.shares.val) :
    BalancedVault q ∧ 0 < q.state.shares.val ∧ BackingLE b q := by
  induction path with
  | refl => exact ⟨hb, hs, le_rfl⟩
  | tail _ step ih =>
    obtain ⟨edge, live⟩ := step
    exact ⟨owned_vault_history (.single edge) ih.1, live,
      backing_trans ih.2.1 ih.2.2 (backing_step ih.1 ih.2.1 edge)⟩

/-- A full redemption followed by fresh initialization defeats cancellation
    through the intermediate zero. The Rust regression uses the same totals. -/
theorem empty_reset_witness :
    10 * 0 ≤ 0 * 3 ∧ 0 * 1 ≤ 1 * 0 ∧ ¬ 10 * 1 ≤ 1 * 3 := by decide

end LeanDeFi
