import LeanDeFi.Vault.Reachability

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- Recover the exact integral claim and both conservation equations from
    a completed, successful call. No assumptions on the order of slots. -/
theorem exit_receipt {N : Usize} {b q : VBook N} {i : Usize} {u v : U64}
    (hb : BalancedVault b)
    (hr : Ledger.positions.redeem_all b i = ok (.Ok (q, u, v))) :
    (claims b.balances)[i.val]? = some v.val ∧
    u.val = entitlement b.state.assets.val b.state.shares.val v.val ∧
    b.state.assets.val = q.state.assets.val + u.val ∧
    b.state.shares.val = q.state.shares.val + v.val ∧
    claims q.balances = (claims b.balances).set i.val 0 := by
  have ref := redeem_all_refines b i
  split at ref
  · cases Result.ok_injective (ref.symm.trans hr)
  obtain ⟨h, hit, _⟩ := ref
  have bound := holding_le_supply hb hit
  have spec := redeem_all_exact hb hit
  rw [hr] at spec
  unfold PaysOut at spec
  dsimp only [] at spec
  split at spec
  · cases Result.ok_injective spec
  obtain ⟨out, x, y, eq, ex, ey, a, s, balances⟩ := spec
  have same := Result.ok_injective eq
  cases same
  have enough : entitlement b.state.assets.val b.state.shares.val h.val ≤
      b.state.assets.val := by
    by_cases empty : b.state.shares.val = 0
    · simp [entitlement, empty]
    have valid := hb.1
    unfold VaultValid at valid
    exact (entitlement_limits (by omega) (by omega) bound).1
  refine ⟨by rw [ey, hit], by rw [ey, ex], by omega, by omega, balances⟩

/-- A committed exit at the same balance later in a live interval pays
    at least the original floor quote, including after other holders exit. -/
theorem later_exit_pays {N : Usize} {b q out : VBook N} {i : Usize} {u v : U64}
    (hb : BalancedVault b) (hs : 0 < b.state.shares.val)
    (path : Relation.ReflTransGen LiveStep b q)
    (same : (claims b.balances)[i.val]? = (claims q.balances)[i.val]?)
    (hr : Ledger.positions.redeem_all q i = ok (.Ok (out, u, v))) :
    entitlement b.state.assets.val b.state.shares.val
      ((claims b.balances)[i.val]?.getD 0) ≤ u.val := by
  have hq := (live_history path hb hs).1
  obtain ⟨hit, pay, _⟩ := exit_receipt hq hr
  have bound := holder_monotone hb hs path ⟨same.trans hit, hit⟩
  rw [hit] at bound
  rw [pay]
  exact bound

/-- A sequence of whole-balance calls. Errors leave the book intact.
    The last two indices count paid assets and burned shares in naturals. -/
inductive ExitTrace {N : Usize} : VBook N → VBook N → Nat → Nat → Prop
  | start (b) : ExitTrace b b 0 0
  | pay {b q out paid burned i u v} (prev : ExitTrace b q paid burned)
      (hr : Ledger.positions.redeem_all q i = ok (.Ok (out, u, v))) :
      ExitTrace b out (paid + u.val) (burned + v.val)
  | refuse {b q paid burned i e} (prev : ExitTrace b q paid burned)
      (hr : Ledger.positions.redeem_all q i = ok (.Err e)) :
      ExitTrace b q paid burned

/-- Telescoping conservation for every finite prefix of an exit sequence. -/
theorem exit_trace_conserves {N : Usize} {b q : VBook N} {paid burned : Nat}
    (hb : BalancedVault b) (path : ExitTrace b q paid burned) :
    BalancedVault q ∧ b.state.assets.val = q.state.assets.val + paid ∧
      b.state.shares.val = q.state.shares.val + burned := by
  induction path with
  | start => exact ⟨hb, rfl, rfl⟩
  | refuse _ _ ih => exact ih hb
  | pay _ hr ih =>
    specialize ih hb
    obtain ⟨_, _, a, s, _⟩ := exit_receipt ih.1 hr
    exact ⟨owned_vault_history (redemption_step hr) ih.1, by omega, by omega⟩

/-- Conditioning on full exit avoids assuming that the supplied order visits
    every active holder. Sequential payouts exactly exhaust the initial assets.
    The gap relative to the sum of initial quotes is strictly below k. -/
theorem full_exit_gap {N : Usize} {b q : VBook N} {paid burned : Nat}
    (hb : BalancedVault b) (live : 0 < b.state.shares.val)
    (path : ExitTrace b q paid burned) (empty : q.state.shares.val = 0) :
    paid = b.state.assets.val ∧ burned = b.state.shares.val ∧
    quotedSum b.state.assets.val b.state.shares.val (claims b.balances) ≤ paid ∧
    paid < quotedSum b.state.assets.val b.state.shares.val (claims b.balances) +
      activeCount (claims b.balances) := by
  obtain ⟨hq, a, s⟩ := exit_trace_conserves hb path
  have az := hq.1.mpr empty
  have total : (claims b.balances).sum = b.state.shares.val := hb.2
  have bound := snapshot_shortfall (a := b.state.assets.val) live total
  omega

end LeanDeFi
