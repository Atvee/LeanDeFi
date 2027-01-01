import LeanDeFi.Refinement.Ownership
import LeanDeFi.AMM.PoolHistory
import LeanDeFi.Vault.History

open Aeneas Aeneas.Std Result

namespace LeanDeFi

abbrev LPBook (N : Usize) := Ledger.Owned Ledger.Pool N
abbrev VBook (N : Usize) := Ledger.Owned Ledger.Vault N
abbrev Flow (α : Type) := Reply (α × U64 × U64)
abbrev Exchange (N : Usize) := Reply (LPBook N × U64 × U64 × U64)

def BalancedPool {N : Usize} (b : LPBook N) : Prop :=
  PoolValid b.state ∧ Reconciles (claims b.balances) 1 b.state.shares.val

def BalancedVault {N : Usize} (b : VBook N) : Prop :=
  VaultValid b.state ∧ Reconciles (claims b.balances) 0 b.state.shares.val

/-- The same admission predicate as the base constructor, followed by a single
    allocation of exactly the circulating supply. -/
theorem open_pool_refines (N : Usize) (x y f : U64) (who : Usize) :
    if x.val ≤ 1 ∨ y.val = 0 ∨ 10000 ≤ f.val then
      Ledger.positions.open_pool N x y f who = ok (.Err (.Pool .Invalid))
    else PoolValid ⟨x,y,x,f⟩ ∧
      Places (Ledger.positions.open_pool N x y f who)
        (fun out : Slots N => ⟨⟨x,y,x,f⟩, out⟩)
        (postSpec (List.replicate N.val 0) who.val (x.val - 1) true) := by
  have h := new_refines x y f
  by_cases bad : x.val ≤ 1 ∨ y.val = 0 ∨ 10000 ≤ f.val
  · rw [ite_eq_left bad] at h ⊢
    simp [Ledger.positions.open_pool, h]
  rw [ite_eq_right bad] at h ⊢
  have hd := debit_refines x Ledger.LOCKED
  have one : Ledger.LOCKED.val = 1 := by unfold Ledger.LOCKED; rfl
  rw [debitSpec, one, ite_eq_left (by omega : 1 ≤ x.val)] at hd
  obtain ⟨n, hn, en⟩ := accepted hd
  refine ⟨h.2, ?_⟩
  simp only [Ledger.positions.open_pool, h.1, hn, Aeneas.Std.bind_ok, ← en, ← claims_empty]
  exact package_post _ who n true _

theorem open_vault_refines (N : Usize) :
    ∃ b, Ledger.positions.open_vault N = ok b ∧ b.state.assets.val = 0 ∧
      b.state.shares.val = 0 ∧ claims b.balances = List.replicate N.val 0 := by
  exact ⟨_, rfl, rfl, rfl, claims_empty N⟩

/-- Route a typed refusal from the base pool. On success retain the exact
    state and transfers, then check only the specified account. -/
def RoutesLP {N : Usize} (run : Result (Flow (LPBook N))) (b : LPBook N)
    (who : Usize) (n : U64) (mint : Bool) : LPResult → Prop
  | .Err e => run = ok (.Err (.Pool e))
  | .Ok (q,x,y) => Places run (fun out : Slots N => (⟨q,out⟩, x, y))
      (postSpec (claims b.balances) who.val n.val mint)

theorem lp_defined {p : Ledger.Pool} {run : Result LPResult} {spec : Liquidity}
    (h : ReturnsLP p run spec) : ∃ r, run = ok r := by
  cases spec with
  | moved .. =>
    obtain ⟨_, _, _, hr, _⟩ := h
    exact ⟨_, hr⟩
  | dust | insufficient | capacity | slippage =>
    simp only [ReturnsLP] at h
    exact ⟨_, h⟩

theorem provide_refines {N : Usize} (b : LPBook N) (who : Usize) (m mx my : U64)
    (hp : PoolValid b.state) :
    ∃ r, Ledger.pool.Pool.deposit b.state m mx my = ok r ∧
      RoutesLP (Ledger.positions.provide b who m mx my) b who m true r := by
  obtain ⟨r, hr⟩ := lp_defined (deposit_refines b.state m mx my hp.1.2.1)
  refine ⟨r, hr, ?_⟩
  simp only [Ledger.positions.provide, hr, Aeneas.Std.bind_ok]
  cases r with
  | Err e => rfl
  | Ok data =>
    obtain ⟨q, x, y⟩ := data
    exact package_post b.balances who m true (fun out => ((⟨q,out⟩ : LPBook N), x, y))

theorem remove_refines {N : Usize} (b : LPBook N) (who : Usize) (burn : U64) :
    ∃ r, Ledger.pool.Pool.withdraw b.state burn = ok r ∧
      RoutesLP (Ledger.positions.remove b who burn) b who burn false r := by
  obtain ⟨r, hr⟩ := lp_defined (withdraw_refines b.state burn)
  refine ⟨r, hr, ?_⟩
  simp only [Ledger.positions.remove, hr, Aeneas.Std.bind_ok]
  cases r with
  | Err e => rfl
  | Ok data =>
    obtain ⟨q, x, y⟩ := data
    exact package_post b.balances who burn false (fun out => ((⟨q,out⟩ : LPBook N), x, y))

def RoutesVault {N : Usize} (run : Result (Flow (VBook N))) (b : VBook N)
    (who : Usize) (a : Ledger.Action) : ChangeResult → Prop
  | .Err e => run = ok (.Err (.Vault e))
  | .Ok c => Places run (fun out : Slots N => (⟨c.next, out⟩, c.assets, c.shares))
      (postSpec (claims b.balances) who.val c.shares.val (increases (request a)))

theorem vault_defined {run : Result ChangeResult} {spec : VaultResult}
    (h : Books run spec) : ∃ r, run = ok r := by
  cases spec with
  | changed .. =>
    obtain ⟨_, hr, _⟩ := h
    exact ⟨_, hr⟩
  | invalid | dust | insufficient | overflow =>
    simp only [Books] at h
    exact ⟨_, h⟩

/-- In particular an asset-denominated withdrawal debits the ceiling number
    of shares returned by the underlying operation. -/
theorem transact_refines {N : Usize} (b : VBook N) (who : Usize) (a : Ledger.Action) :
    ∃ r, Ledger.vault.Vault.apply b.state a = ok r ∧
      RoutesVault (Ledger.positions.transact b who a) b who a r := by
  obtain ⟨r, hr⟩ := vault_defined (apply_refines b.state a)
  refine ⟨r, hr, ?_⟩
  have direction :
      (match a with
       | .Deposit _ => ok true
       | .Mint _ => ok true
       | .Withdraw _ => ok false
       | .Redeem _ => ok false) = (ok (increases (request a)) : Result Bool) := by
    cases a <;> rfl
  simp only [Ledger.positions.transact, direction, Aeneas.Std.bind_ok, hr]
  cases r with
  | Err e => rfl
  | Ok c =>
    exact package_post b.balances who c.shares (increases (request a))
      (fun out => ((⟨c.next,out⟩ : VBook N), c.assets, c.shares))

def RoutesOrder {N : Usize} (run : Result (Exchange N)) (b : LPBook N) : FillResult → Prop
  | .Err e => run = ok (.Err (.Pool e))
  | .Ok f => run = ok (.Ok (⟨f.pool, b.balances⟩, f.input, f.output, f.fee))

theorem order_defined {p : Ledger.Pool} {run : Result FillResult} {spec : Receipt}
    (h : Reports p run spec) : ∃ r, run = ok r := by
  cases spec with
  | filled .. =>
    obtain ⟨_, hr, _⟩ := h
    exact ⟨_, hr⟩
  | invalid | dust | slippage | capacity =>
    simp only [Reports] at h
    exact ⟨_, h⟩

theorem exchange_refines {N : Usize} (b : LPBook N) (side : Ledger.Side)
    (order : Ledger.Order) (hp : PoolValid b.state) :
    ∃ r, Ledger.pool.Pool.settle b.state side order = ok r ∧
      RoutesOrder (Ledger.positions.exchange b side order) b r := by
  obtain ⟨r, hr⟩ := order_defined (settle_refines b.state side order hp)
  refine ⟨r, hr, ?_⟩
  cases order <;>
    simp only [Ledger.positions.exchange, Ledger.pool.Pool.swap, Ledger.pool.Pool.exact_out,
      hr, Aeneas.Std.bind_ok] <;> cases r <;> rfl

/-- A donation moves assets only. A zero contribution is dust even if the vault is empty. -/
theorem donate_refines {N : Usize} (b : VBook N) (amount : U64) :
    if amount.val = 0 then
      Ledger.positions.donate b amount = ok (.Err (.Vault .Dust))
    else if b.state.shares.val = 0 then
      Ledger.positions.donate b amount = ok (.Err .EmptyVault)
    else if b.state.assets.val + amount.val ≤ limit then
      ∃ a : U64, Ledger.positions.donate b amount = ok (.Ok ⟨⟨a,b.state.shares⟩,b.balances⟩) ∧
        a.val = b.state.assets.val + amount.val
    else Ledger.positions.donate b amount = ok (.Err .Capacity) := by
  have za : amount = 0#u64 ↔ amount.val = 0 := UScalar.eq_equiv amount (0#u64)
  have zs : b.state.shares = 0#u64 ↔ b.state.shares.val = 0 :=
    UScalar.eq_equiv b.state.shares (0#u64)
  unfold Ledger.positions.donate
  by_cases zero : amount.val = 0
  · rw [ite_eq_left zero, ite_eq_left (za.mpr zero)]
  rw [ite_eq_right zero]
  by_cases empty : b.state.shares.val = 0
  · rw [ite_eq_left empty, ite_eq_right (mt za.mp zero), ite_eq_left (zs.mpr empty)]
  rw [ite_eq_right empty]
  have h := credit_refines b.state.assets amount
  unfold creditSpec fit at h
  by_cases room : b.state.assets.val + amount.val ≤ limit
  · rw [ite_eq_left room] at h ⊢
    obtain ⟨a, ha, ea⟩ := accepted h
    exact ⟨a, by simp [za, zs, zero, empty, ha], ea⟩
  · rw [ite_eq_right room] at h ⊢
    simp [za, zs, zero, empty, refused h]

end LeanDeFi
