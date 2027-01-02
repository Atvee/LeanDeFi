import LeanDeFi.Invariants.ShareTransfer
import LeanDeFi.Refinement.Ownership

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

/-- The destination guard and both typed failures are part of the contract.
    In the successful debit branch the credit must read the intermediate array. -/
theorem transfer_shares_refines {T : Type} {N : Usize} (b : Ledger.Owned T N)
    (src dst : Usize) (n : U64) :
    Places (Ledger.positions.transfer_shares b src dst n)
      (fun xs : Slots N => ⟨b.state, xs⟩)
      (shareTransferSpec (claims b.balances) src.val dst.val n.val) := by
  unfold Ledger.positions.transfer_shares shareTransferSpec
  have len : (claims b.balances).length = N.val := by simp [claims]
  rw [len]
  by_cases bad : N.val ≤ dst.val
  · rw [ite_eq_left (show dst ≥ N from bad), ite_eq_left bad]
    rfl
  rw [ite_eq_right (show ¬ dst ≥ N from bad), ite_eq_right bad]
  have h := post_refines b.balances src n false
  cases he : postSpec (claims b.balances) src.val n.val false with
  | unknown | capacity | insufficient =>
    simp only [he, Places] at h
    simp [h, Places]
  | recorded mid =>
    rw [he] at h
    obtain ⟨v,hv,ev⟩ := h
    simp only [hv, Aeneas.Std.bind_ok, id_eq, ← ev]
    exact package_post v dst n true (fun out => (⟨b.state, out⟩ : Ledger.Owned T N))

/-- A representable total is enough for liveness. No separate headroom
    hypothesis on the recipient is needed. -/
theorem transfer_succeeds {T : Type} {N : Usize} (b : Ledger.Owned T N)
    (src dst : Usize) (n : U64) (bound : (claims b.balances).sum ≤ limit)
    (known : dst.val < N.val)
    (funded : ∃ a, (claims b.balances)[src.val]? = some a ∧ n.val ≤ a) :
    ∃ q, Ledger.positions.transfer_shares b src dst n = ok (.Ok q) := by
  have good : dst.val < (claims b.balances).length := by simpa [claims] using known
  obtain ⟨ys, law⟩ := share_transfer_admitted bound good funded
  have run := transfer_shares_refines b src dst n
  rw [law] at run
  obtain ⟨_, hr, _⟩ := run
  exact ⟨_, hr⟩

theorem transfer_exact {T : Type} {N : Usize} {b q : Ledger.Owned T N}
    {src dst : Usize} {n : U64}
    (hr : Ledger.positions.transfer_shares b src dst n = ok (.Ok q)) :
    q.state = b.state ∧
    ShareEffects (claims b.balances) (claims q.balances) src.val dst.val n.val := by
  obtain ⟨out, eq, spec⟩ := placed_success (transfer_shares_refines b src dst n) hr
  cases eq
  exact ⟨rfl, share_transfer_effects spec⟩

/-- Reconciliation with a machine-word supply rules out capacity rejection.
    The locked amount can be zero (vault) or one (pool). -/
theorem reconciled_transfer_iff {T : Type} {N : Usize} (b : Ledger.Owned T N)
    (src dst : Usize) (n supply : U64) (locked : Nat)
    (balanced : Reconciles (claims b.balances) locked supply.val) :
    (∃ q, Ledger.positions.transfer_shares b src dst n = ok (.Ok q)) ↔
    dst.val < N.val ∧ (∃ a, (claims b.balances)[src.val]? = some a ∧ n.val ≤ a) := by
  constructor
  · rintro ⟨q, hr⟩
    refine ⟨?_, (transfer_exact hr).2.2.1⟩
    obtain ⟨_, _, recorded⟩ := placed_success (transfer_shares_refines b src dst n) hr
    by_contra bad
    have outside : (claims b.balances).length ≤ dst.val := by
      simpa [claims] using Nat.le_of_not_lt bad
    rw [shareTransferSpec, ite_eq_left outside] at recorded
    contradiction
  · rintro ⟨known, funded⟩
    have cap : supply.val < 2^64 := supply.hBounds
    have bound : (claims b.balances).sum ≤ limit := by
      unfold Reconciles at balanced
      unfold limit
      omega
    exact transfer_succeeds b src dst n bound known funded

def transferAfter {T : Type} {N : Usize} (before : Ledger.Owned T N) :
    Reply (Ledger.Owned T N) → Ledger.Owned T N
  | .Err _ => before
  | .Ok after => after

theorem transfer_retains {T : Type} {N : Usize} {b : Ledger.Owned T N}
    {src dst : Usize} {n : U64} {r : Reply (Ledger.Owned T N)}
    (hr : Ledger.positions.transfer_shares b src dst n = ok r) :
    (transferAfter b r).state = b.state ∧
    (claims (transferAfter b r).balances).sum = (claims b.balances).sum := by
  cases r with
  | Err _ => exact ⟨rfl, rfl⟩
  | Ok q =>
    obtain ⟨state, effects⟩ := transfer_exact hr
    exact ⟨state, effects.1.symm⟩

end LeanDeFi
