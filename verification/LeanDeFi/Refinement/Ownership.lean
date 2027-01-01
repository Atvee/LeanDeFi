import LeanDeFi.Invariants.Ownership
import LeanDeFi.Refinement.Ledger

open Aeneas Aeneas.Std Result

namespace LeanDeFi

abbrev Slots (N : Usize) := Aeneas.Std.Array U64 N
abbrev Reply (α : Type) := core.result.Result α Ledger.PositionError

def claims {N : Usize} (xs : Slots N) : List Nat := xs.val.map fun x => x.val

/-- The public result also carries the protocol state and the reported flows.
    The argument pack specifies those fields independently of the array update. -/
def Places {N : Usize} {α : Type} (run : Result (Reply α)) (pack : Slots N → α) :
    Posting → Prop
  | .unknown => run = ok (.Err .UnknownOwner)
  | .insufficient => run = ok (.Err .InsufficientShares)
  | .capacity => run = ok (.Err .Capacity)
  | .recorded ys => ∃ out, run = ok (.Ok (pack out)) ∧ claims out = ys

theorem claims_empty (N : Usize) :
    claims (Aeneas.Std.Array.repeat N (0#u64)) = List.replicate N.val 0 := by
  simp [claims, List.map_replicate]

theorem claims_set {N : Usize} (xs : Slots N) (i : Usize) (v : U64) :
    claims (xs.set i v) = (claims xs).set i.val v.val := by
  simp [claims, List.map_set]

/-- The array guard discharges both read and write bounds. Bad indices return
    a typed error, never a failed array operation in the outer semantics. -/
theorem post_refines {N : Usize} (xs : Slots N) (i : Usize) (n : U64) (mint : Bool) :
    Places (Ledger.positions.post xs i n mint) id
      (postSpec (claims xs) i.val n.val mint) := by
  unfold Ledger.positions.post postSpec
  by_cases bad : N.val ≤ i.val
  · have h : (claims xs).length ≤ i.val := by simpa [claims] using bad
    rw [ite_eq_left (show i ≥ N from bad), List.getElem?_eq_none h]
    rfl
  rw [ite_eq_right (show ¬ i ≥ N from bad)]
  have hi : i.val < xs.val.length := by rw [Aeneas.Std.Array.property]; omega
  let old := xs.val[i.val]
  have hit : xs.val[i.val]? = some old := List.getElem?_eq_getElem hi
  have ho : (claims xs)[i.val]? = some old.val := by simp [claims, hit]
  have read : xs.index_usize i = ok old := by
    simp only [Aeneas.Std.Array.index_usize, Aeneas.Std.Array.getElem?_Usize_eq, hit]
  have write (v : U64) : xs.update i v = ok (xs.set i v) := by
    simp only [Aeneas.Std.Array.update, Aeneas.Std.Array.getElem?_Usize_eq, hit]
    rfl
  simp only [read, Aeneas.Std.bind_ok, ho]
  cases mint with
  | true =>
    have h := credit_refines old n
    unfold creditSpec fit at h
    simp only [↓reduceIte]
    by_cases fits : old.val + n.val ≤ limit
    · rw [ite_eq_left fits] at h ⊢
      obtain ⟨v, hv, ev⟩ := accepted h
      exact ⟨xs.set i v, by simp [hv, write], by rw [claims_set, ev]⟩
    · rw [ite_eq_right fits] at h ⊢
      simp [refused h, Places]
  | false =>
    have h := debit_refines old n
    unfold debitSpec at h
    simp only [Bool.false_eq_true, ↓reduceIte]
    by_cases enough : n.val ≤ old.val
    · rw [ite_eq_left enough] at h ⊢
      obtain ⟨v, hv, ev⟩ := accepted h
      exact ⟨xs.set i v, by simp [hv, write], by rw [claims_set, ev]⟩
    · rw [ite_eq_right enough] at h ⊢
      simp [refused h, Places]

theorem package_post {N : Usize} {α : Type} (xs : Slots N) (i : Usize) (n : U64)
    (mint : Bool) (pack : Slots N → α) :
    Places (do
      let r ← Ledger.positions.post xs i n mint
      match r with
      | .Ok out => ok (.Ok (pack out))
      | .Err e => ok (.Err e)) pack (postSpec (claims xs) i.val n.val mint) := by
  have h := post_refines xs i n mint
  cases he : postSpec (claims xs) i.val n.val mint with
  | unknown | insufficient | capacity =>
    simp only [he, Places] at h
    simp [h, Places]
  | recorded ys =>
    rw [he] at h
    obtain ⟨v, hv, ev⟩ := h
    exact ⟨v, by simp [hv], ev⟩

theorem snapshot_refines {N : Usize} {T : Type} (b : Ledger.Owned T N) :
    Ledger.positions.snapshot b = ok (b.state, b.balances) := by rfl

end LeanDeFi
