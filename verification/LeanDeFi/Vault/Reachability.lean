import LeanDeFi.Refinement.Redemption

open Aeneas Aeneas.Std Result

namespace LeanDeFi

def AtParity : VaultResult → Prop
  | .changed x t _ _ => x = t
  | _ => True

/-- The first admitted action after any empty state restores a unit rate. -/
theorem empty_price_parity {r : VaultResult} (q : VaultRequest)
    (eq : vaultSpec 0 0 q = r) : AtParity r := by
  subst r
  cases q <;>
    simp only [vaultSpec, vaultPrice, pricedBook, book, closeTotals,
      Bool.false_eq_true, ↓reduceIte] <;>
    split_ifs <;> first | exact True.intro | rfl

theorem empty_transact_parity {N : Usize} {b : VBook N} {i : Usize} {act : Ledger.Action}
    {r : Flow (VBook N)} (a : b.state.assets.val = 0) (s : b.state.shares.val = 0)
    (hr : Ledger.positions.transact b i act = ok r) :
    (flowAfter b r).state.assets.val = (flowAfter b r).state.shares.val := by
  cases r with
  | Err _ => exact a.trans s.symm
  | Ok data =>
    obtain ⟨q, x, y⟩ := data
    obtain ⟨raw, call, route⟩ := transact_refines b i act
    cases raw with
    | Err e =>
      simp only [RoutesVault, hr] at route
      cases Result.ok_injective route
    | Ok c =>
      simp only [RoutesVault] at route
      obtain ⟨out, eq, _⟩ := placed_success route hr
      cases eq
      have spec := apply_refines b.state act
      rw [call, a, s] at spec
      cases he : vaultSpec 0 0 (request act) with
      | invalid | dust | overflow | insufficient =>
        simp only [he, Books] at spec
        cases Result.ok_injective spec
      | changed x t u v =>
        rw [he] at spec
        obtain ⟨w, hw, ea, es, _, _⟩ := spec
        have same := Result.ok_injective hw
        cases same
        exact ea.trans ((show x = t from empty_price_parity (request act) he).trans es.symm)

/-- The zero-supply case cannot use cancellation of an exchange rate. -/
theorem empty_step_parity {N : Usize} {b q : VBook N}
    (hb : BalancedVault b) (s : b.state.shares.val = 0) (edge : OwnedVaultStep b q) :
    q.state.assets.val = q.state.shares.val := by
  have a := hb.1.mpr s
  cases edge with
  | transact h => exact empty_transact_parity a s h
  | transfer h =>
    rw [(transfer_retains h).1]
    exact a.trans s.symm
  | @donate n r h =>
    cases r with
    | Err _ => exact a.trans s.symm
    | Ok q =>
      have impossible := donation_strict h
      rw [a, s, Nat.zero_mul, Nat.mul_zero] at impossible
      omega

/-- Every state reachable from the public constructor has at least one asset
    unit per share. This is stronger than validity of arbitrary loaded totals. -/
theorem reachable_backing {N : Usize} {b q : VBook N}
    (init : Ledger.positions.open_vault N = ok b)
    (path : Relation.ReflTransGen OwnedVaultStep b q) :
    BalancedVault q ∧ q.state.shares.val ≤ q.state.assets.val := by
  induction path with
  | refl =>
    obtain ⟨z, eq, a, s, _⟩ := open_vault_refines N
    have same := Result.ok_injective (eq.symm.trans init)
    subst z
    exact ⟨initial_vault_balanced init, by omega⟩
  | @tail p q _ edge ih =>
    refine ⟨owned_vault_history (.single edge) ih.1, ?_⟩
    by_cases empty : p.state.shares.val = 0
    · exact (empty_step_parity ih.1 empty edge).symm.le
    have live : 0 < p.state.shares.val := by omega
    have rising := backing_step ih.1 live edge
    unfold BackingLE at rising
    apply Nat.le_of_mul_le_mul_right _ live
    rw [Nat.mul_comm q.state.shares.val]
    exact le_trans (Nat.mul_le_mul_right _ ih.2) rising

/-- On a reachable book the owner can always cash out a positive balance.
    This is about a successful generated return, without assumptions on external payment. -/
theorem reachable_exit {N : Usize} {b q : VBook N} {i : Usize} {h : Nat}
    (init : Ledger.positions.open_vault N = ok b)
    (path : Relation.ReflTransGen OwnedVaultStep b q)
    (hit : (claims q.balances)[i.val]? = some h) (pos : 0 < h) :
    ∃ (next : VBook N) (paid burned : U64),
      Ledger.positions.redeem_all q i = ok (.Ok (next, paid, burned)) ∧
      paid.val = entitlement q.state.assets.val q.state.shares.val h ∧
      h ≤ paid.val ∧ burned.val = h ∧ BalancedVault next ∧
      claims next.balances = (claims q.balances).set i.val 0 := by
  obtain ⟨hb, rate⟩ := reachable_backing init path
  have funded := holding_le_supply hb hit
  have live : 0 < q.state.shares.val := by omega
  have minPay : h ≤ entitlement q.state.assets.val q.state.shares.val h :=
    (Nat.le_div_iff_mul_le live).2 (Nat.mul_le_mul_left h rate)
  have paid := redeem_all_exact hb hit
  unfold PaysOut at paid
  dsimp only [] at paid
  split at paid
  · omega
  obtain ⟨next, x, y, hr, ex, ey, _, _, balances⟩ := paid
  exact ⟨next, x, y, hr, ex, by omega, ey,
    owned_vault_history (redemption_step hr) hb, balances⟩

/-- At equal endpoint holdings a live interval cannot lower the integral
    claim. Endpoint equality suffices even if the holder traded in between. -/
theorem holder_monotone {N : Usize} {b q : VBook N} {i h : Nat}
    (hb : BalancedVault b) (hs : 0 < b.state.shares.val)
    (path : Relation.ReflTransGen LiveStep b q)
    (same : (claims b.balances)[i]? = some h ∧ (claims q.balances)[i]? = some h) :
    entitlement b.state.assets.val b.state.shares.val
      ((claims b.balances)[i]?.getD 0) ≤
    entitlement q.state.assets.val q.state.shares.val
      ((claims q.balances)[i]?.getD 0) := by
  obtain ⟨_, ht, rate⟩ := live_history path hb hs
  rw [same.1, same.2]
  exact entitlement_mono h hs ht rate

end LeanDeFi
