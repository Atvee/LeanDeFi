import LeanDeFi.Refinement.Books
import LeanDeFi.Refinement.ShareTransfer

open Aeneas Aeneas.Std Result

namespace LeanDeFi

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
  | transfer {b src dst n r} (h : Ledger.positions.transfer_shares b src dst n = ok r) :
      OwnedVaultStep b (transferAfter b r)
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
    | transfer h =>
      obtain ⟨state, total⟩ := transfer_retains h
      unfold BalancedVault Reconciles
      rw [state, total]
      exact ih
    | transact h => exact transact_balanced ih h
    | donate h => exact (donation_balanced ih h).1

/-- An LP success identifies exactly the original pool execution, the returned
    transfers, and the owner posting. No account error can synthesize a success. -/
theorem routed_lp_success {N : Usize} {b q : LPBook N} {i : Usize} {n x y : U64}
    {mint : Bool} {raw : Result LPResult} {run : Result (Flow (LPBook N))}
    (h : ∃ r, raw = ok r ∧ RoutesLP run b i n mint r)
    (hr : run = ok (.Ok (q,x,y))) :
    raw = ok (.Ok (q.state,x,y)) ∧
      postSpec (claims b.balances) i.val n.val mint = .recorded (claims q.balances) := by
  obtain ⟨r, call, route⟩ := h
  cases r with
  | Err e =>
    simp only [RoutesLP, hr] at route
    cases Result.ok_injective route
  | Ok data =>
    obtain ⟨p, u, v⟩ := data
    simp only [RoutesLP] at route
    obtain ⟨out, eq, post⟩ := placed_success route hr
    cases eq
    exact ⟨call, post⟩

/-- A successful owner transition projects to one public step. A refusal
    projects to a zero-length path, even after a successful aggregate quote. -/
def Projects {N : Usize} (b q : LPBook N) : Prop :=
  BalancedPool q ∧ Relation.ReflTransGen PublicPoolStep b.state q.state

theorem provide_balanced {N : Usize} {b : LPBook N} {i : Usize} {m mx my : U64}
    {r : Flow (LPBook N)} (hb : BalancedPool b)
    (hr : Ledger.positions.provide b i m mx my = ok r) : Projects b (flowAfter b r) := by
  cases r with
  | Err _ => exact ⟨hb, .refl⟩
  | Ok data =>
    obtain ⟨q,x,y⟩ := data
    obtain ⟨call, post⟩ := routed_lp_success (provide_refines b i m mx my hb.1) hr
    have path : Relation.ReflTransGen PublicPoolStep b.state q.state :=
      .single (.deposit call)
    obtain ⟨spec, _⟩ := lp_returned (deposit_refines b.state m mx my hb.1.1.2.1) call
    simp only [depositSpec, fundSpec] at spec
    split_ifs at spec
    injection spec with ex ey s eu ev
    exact ⟨⟨(public_pool_history path hb.1).1, post_reconciles hb.2 post s.symm⟩, path⟩

theorem remove_balanced {N : Usize} {b : LPBook N} {i : Usize} {n : U64}
    {r : Flow (LPBook N)} (hb : BalancedPool b)
    (hr : Ledger.positions.remove b i n = ok r) : Projects b (flowAfter b r) := by
  cases r with
  | Err _ => exact ⟨hb, .refl⟩
  | Ok data =>
    obtain ⟨q,x,y⟩ := data
    obtain ⟨call, post⟩ := routed_lp_success (remove_refines b i n) hr
    have path : Relation.ReflTransGen PublicPoolStep b.state q.state :=
      .single (.withdraw call)
    obtain ⟨spec, _⟩ := lp_returned (withdraw_refines b.state n) call
    simp only [withdrawSpec] at spec
    split_ifs at spec
    injection spec with ex ey s eu ev
    have ds : b.state.shares.val = q.state.shares.val + n.val := by omega
    exact ⟨⟨(public_pool_history path hb.1).1, post_reconciles hb.2 post ds⟩, path⟩

theorem settled_supply {p : Ledger.Pool} {side : Ledger.Side} {order : Ledger.Order}
    {f : Ledger.Fill} (hp : PoolValid p)
    (h : Ledger.pool.Pool.settle p side order = ok (.Ok f)) :
    f.pool.shares = p.shares := by
  have r := settle_refines p side order hp
  rw [h] at r
  cases e : tradeSpec p.x.val p.y.val p.fee.val (reversed side) (readOrder order) with
  | filled =>
    rw [e] at r
    obtain ⟨out, hr, _, _, hs, _⟩ := r
    have eq := Result.ok_injective hr
    cases eq
    exact hs
  | invalid | capacity | dust | slippage =>
    simp only [e, Reports] at r
    cases Result.ok_injective r

theorem exchange_balanced {N : Usize} {b : LPBook N} {side : Ledger.Side}
    {order : Ledger.Order} {r : Exchange N} (hb : BalancedPool b)
    (hr : Ledger.positions.exchange b side order = ok r) :
    Projects b (tradeAfter b r) ∧ (tradeAfter b r).balances = b.balances := by
  cases r with
  | Err _ => exact ⟨⟨hb, .refl⟩, rfl⟩
  | Ok data =>
    obtain ⟨q,g,o,fee⟩ := data
    obtain ⟨raw, call, route⟩ := exchange_refines b side order hb.1
    cases raw with
    | Err e =>
      simp only [RoutesOrder, hr] at route
      cases Result.ok_injective route
    | Ok f =>
      simp only [RoutesOrder] at route
      have same := Result.ok_injective (route.symm.trans hr)
      cases same
      have edge : PublicPoolStep b.state f.pool := by
        cases order with
        | Input g m =>
          exact PublicPoolStep.swap (p := b.state) (side := side)
            (g := g) (minOut := m) (r := .Ok f) call
        | Output w m =>
          exact PublicPoolStep.exactOut (p := b.state) (side := side)
            (want := w) (maxIn := m) (r := .Ok f) call
      have path := Relation.ReflTransGen.single edge
      refine ⟨⟨⟨(public_pool_history path hb.1).1, ?_⟩, path⟩, rfl⟩
      change Reconciles (claims b.balances) 1 f.pool.shares.val
      rw [settled_supply hb.1 call]
      exact hb.2

inductive OwnedPoolStep {N : Usize} : LPBook N → LPBook N → Prop
  | transfer {b src dst n r} (h : Ledger.positions.transfer_shares b src dst n = ok r) :
      OwnedPoolStep b (transferAfter b r)
  | provide {b i m mx my r} (h : Ledger.positions.provide b i m mx my = ok r) :
      OwnedPoolStep b (flowAfter b r)
  | remove {b i n r} (h : Ledger.positions.remove b i n = ok r) :
      OwnedPoolStep b (flowAfter b r)
  | exchange {b side order r} (h : Ledger.positions.exchange b side order = ok r) :
      OwnedPoolStep b (tradeAfter b r)

theorem step_projects {N : Usize} {b q : LPBook N} (step : OwnedPoolStep b q)
    (hb : BalancedPool b) : Projects b q := by
  cases step with
  | transfer h =>
    obtain ⟨state, total⟩ := transfer_retains h
    unfold Projects BalancedPool Reconciles
    rw [state, total]
    exact ⟨hb, .refl⟩
  | provide h => exact provide_balanced hb h
  | remove h => exact remove_balanced hb h
  | exchange h => exact (exchange_balanced hb h).1

theorem owner_projection {N : Usize} {b q : LPBook N}
    (path : Relation.ReflTransGen OwnedPoolStep b q) (hb : BalancedPool b) :
    Projects b q := by
  induction path with
  | refl => exact ⟨hb, .refl⟩
  | tail _ step ih =>
    have one := step_projects step ih.1
    exact ⟨one.1, ih.2.trans one.2⟩

/-- Every finite owned history reconciles circulating balances and the locked
    share while inheriting the normalized product bound of the aggregate pool. -/
theorem owned_pool_history {N : Usize} {b q : LPBook N}
    (path : Relation.ReflTransGen OwnedPoolStep b q) (hb : BalancedPool b) :
    BalancedPool q ∧ q.state.fee = b.state.fee ∧ NoDilution (point b.state) (point q.state) := by
  obtain ⟨good, aggregate⟩ := owner_projection path hb
  exact ⟨good, (public_pool_history aggregate hb.1).2⟩

end LeanDeFi
