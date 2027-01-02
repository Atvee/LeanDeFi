import LeanDeFi.Vault.Entitlement
import LeanDeFi.Vault.Live

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- The array index is checked even when the vault is empty. The delegated
    action uses the actual share word at that index in the input snapshot. -/
theorem redeem_all_refines {N : Usize} (b : VBook N) (i : Usize) :
    if N.val ≤ i.val then Ledger.positions.redeem_all b i = ok (.Err .UnknownOwner)
    else ∃ h : U64, (claims b.balances)[i.val]? = some h.val ∧
      Ledger.positions.redeem_all b i = Ledger.positions.transact b i (.Redeem h) := by
  unfold Ledger.positions.redeem_all
  by_cases bad : N.val ≤ i.val
  · rw [ite_eq_left bad, ite_eq_left (show i ≥ N from bad)]
  rw [ite_eq_right bad, ite_eq_right (show ¬ i ≥ N from bad)]
  have hi : i.val < b.balances.val.length := by rw [Aeneas.Std.Array.property]; omega
  let h := b.balances.val[i.val]
  have hit : b.balances.val[i.val]? = some h := List.getElem?_eq_getElem hi
  have read : b.balances.index_usize i = ok h := by
    simp only [Aeneas.Std.Array.index_usize, Aeneas.Std.Array.getElem?_Usize_eq, hit]
  exact ⟨h, by simp [claims, hit], by simp only [read, Aeneas.Std.bind_ok]⟩

/-- All outcomes, including a bad index, are already covered by the owned
    history relation. Error retention is part of the caller policy. -/
theorem redemption_step {N : Usize} {b : VBook N} {i : Usize} {r : Flow (VBook N)}
    (hr : Ledger.positions.redeem_all b i = ok r) :
    Relation.ReflTransGen OwnedVaultStep b (flowAfter b r) := by
  have ref := redeem_all_refines b i
  split at ref
  · rw [hr] at ref
    have eq := Result.ok_injective ref
    subst r
    exact .refl
  obtain ⟨h, _, act⟩ := ref
  exact .single (.transact (act.symm.trans hr))

/-- Exact receipt and successor. This uses the pre-state price, zeroes one
    slot and fixes every other slot, including slots with zero claims. -/
def PaysOut {N : Usize} (b : VBook N) (i : Usize) (h : Nat)
    (run : Result (Flow (VBook N))) : Prop :=
  let p := entitlement b.state.assets.val b.state.shares.val h
  if p = 0 then run = ok (.Err (.Vault .Dust))
  else ∃ (q : VBook N) (u v : U64), run = ok (.Ok (q,u,v)) ∧
    u.val = p ∧ v.val = h ∧ q.state.assets.val = b.state.assets.val - p ∧
    q.state.shares.val = b.state.shares.val - h ∧
    claims q.balances = (claims b.balances).set i.val 0

theorem holding_le_supply {N : Usize} {b : VBook N} {i h : Nat}
    (hb : BalancedVault b) (hit : (claims b.balances)[i]? = some h) :
    h ≤ b.state.shares.val := by
  have total := hb.2
  unfold Reconciles at total
  have part := replace_sum hit 0
  omega

theorem held_redemption {N : Usize} (b : VBook N) (i : Usize) (h : U64)
    (hb : BalancedVault b) (hit : (claims b.balances)[i.val]? = some h.val) :
    PaysOut b i h.val (Ledger.positions.transact b i (.Redeem h)) := by
  have upper : b.state.assets.val < 2 ^ 64 := b.state.assets.hBounds
  have bound : b.state.assets.val ≤ limit := by unfold limit; omega
  have spec := redeem_decision hb.1 bound (holding_le_supply hb hit)
  have call := apply_refines b.state (.Redeem h)
  simp only [request, spec, exitSpec] at call
  obtain ⟨raw, eq, route⟩ := transact_refines b i (.Redeem h)
  rw [eq] at call
  unfold PaysOut
  dsimp only []
  by_cases dust : entitlement b.state.assets.val b.state.shares.val h.val = 0
  · rw [ite_eq_left dust] at call ⊢
    simp only [Books] at call
    have same := Result.ok_injective call
    subst raw
    exact route
  rw [ite_eq_right dust] at call ⊢
  obtain ⟨c, hc, a, s, u, v⟩ := call
  have same := Result.ok_injective hc
  subst raw
  simp only [RoutesVault, request, increases, postSpec, v, hit, Bool.false_eq_true,
    ↓reduceIte, le_refl, Nat.sub_self] at route
  obtain ⟨out, run, balances⟩ := route
  exact ⟨⟨c.next, out⟩, c.assets, c.shares, run, u, v, a, s, balances⟩

/-- A total decision for a known holder of a reconciled vault. No caller
    supplied amount, no independent conversion and no width assumption. -/
theorem redeem_all_exact {N : Usize} {b : VBook N} {i : Usize} {h : Nat}
    (hb : BalancedVault b) (hit : (claims b.balances)[i.val]? = some h) :
    PaysOut b i h (Ledger.positions.redeem_all b i) := by
  have ref := redeem_all_refines b i
  split at ref
  next bad =>
    have outside : (claims b.balances).length ≤ i.val := by simpa [claims] using bad
    rw [List.getElem?_eq_none outside] at hit
    contradiction
  obtain ⟨word, hw, eq⟩ := ref
  have value := Option.some.inj (hit.symm.trans hw)
  rw [value, eq]
  exact held_redemption b i word hb hw

end LeanDeFi
