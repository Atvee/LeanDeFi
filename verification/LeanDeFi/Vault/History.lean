import LeanDeFi.Vault.Refinement

open Aeneas Aeneas.Std Result

namespace LeanDeFi

def increases : VaultRequest → Bool
  | .deposit _ | .mint _ => true
  | .withdraw _ | .redeem _ => false

/-- Both flows are strictly positive and both totals agree on emptiness. -/
def Conserves (a s : Nat) (incoming : Bool) : VaultResult → Prop
  | .changed x y u v =>
    (x = 0 ↔ y = 0) ∧ 0 < u ∧ 0 < v ∧
      if incoming then x = a + u ∧ y = s + v else a = x + u ∧ s = y + v
  | _ => True

theorem booked_conserves (a s : Nat) (u v : Option Nat) (incoming : Bool) :
    Conserves a s incoming (pricedBook a s u v incoming) := by
  cases u with
  | none => trivial
  | some x =>
    cases v with
    | none => trivial
    | some y =>
      simp only [pricedBook, book]
      by_cases dust : x = 0 ∨ y = 0
      · rw [ite_eq_left dust]
        exact True.intro
      rw [ite_eq_right dust]
      have hx : 0 < x := by omega
      have hy : 0 < y := by omega
      cases incoming with
      | true =>
        simp only [↓reduceIte]
        by_cases room : a + x ≤ limit ∧ s + y ≤ limit
        · rw [ite_eq_left room, closeTotals]
          have good : a + x = 0 ↔ s + y = 0 := by omega
          rw [ite_eq_left good]
          exact ⟨good, hx, hy, rfl, rfl⟩
        · rw [ite_eq_right room]
          exact True.intro
      | false =>
        simp only [Bool.false_eq_true, ↓reduceIte]
        by_cases enough : x ≤ a ∧ y ≤ s
        · rw [ite_eq_left enough, closeTotals]
          by_cases good : a - x = 0 ↔ s - y = 0
          · rw [ite_eq_left good]
            exact ⟨good, hx, hy, (Nat.sub_add_cancel enough.1).symm,
              (Nat.sub_add_cancel enough.2).symm⟩
          · rw [ite_eq_right good]
            exact True.intro
        · rw [ite_eq_right enough]
          exact True.intro

theorem vault_conserves (a s : Nat) (q : VaultRequest) :
    Conserves a s (increases q) (vaultSpec a s q) := by
  cases q with
  | deposit u => exact booked_conserves a s (some u) (vaultPrice u s a false) true
  | mint v => exact booked_conserves a s (vaultPrice v a s true) (some v) true
  | withdraw u =>
    simp only [vaultSpec, increases]
    split
    · trivial
    · exact booked_conserves _ _ _ _ _
  | redeem v =>
    simp only [vaultSpec, increases]
    split
    · trivial
    · exact booked_conserves _ _ _ _ _

def VaultValid (p : Ledger.Vault) : Prop := p.assets.val = 0 ↔ p.shares.val = 0

theorem change_conserves {p : Ledger.Vault} {q : Ledger.Action} {r : Ledger.Change}
    (hr : Ledger.vault.Vault.apply p q = ok (.Ok r)) :
    VaultValid r.next ∧ 0 < r.assets.val ∧ 0 < r.shares.val ∧
      if increases (request q) then
        r.next.assets.val = p.assets.val + r.assets.val ∧
        r.next.shares.val = p.shares.val + r.shares.val
      else
        p.assets.val = r.next.assets.val + r.assets.val ∧
        p.shares.val = r.next.shares.val + r.shares.val := by
  have h := apply_refines p q
  have law := vault_conserves p.assets.val p.shares.val (request q)
  rw [hr] at h
  cases e : vaultSpec p.assets.val p.shares.val (request q) with
  | invalid | dust | overflow | insufficient =>
    simp only [e, Books] at h
    cases Result.ok_injective h
  | changed a s u v =>
    rw [e] at h law
    obtain ⟨w, hw, ea, es, eu, ev⟩ := h
    have eq := Result.ok_injective hw
    cases eq
    rw [← ea, ← es, ← eu, ← ev] at law
    exact law

def afterChange (p : Ledger.Vault) : ChangeResult → Ledger.Vault
  | .Ok r => r.next
  | .Err _ => p

inductive VaultStep : Ledger.Vault → Ledger.Vault → Prop
  | apply {p q r} (h : Ledger.vault.Vault.apply p q = ok r) : VaultStep p (afterChange p r)

theorem vault_history {p q : Ledger.Vault} (path : Relation.ReflTransGen VaultStep p q)
    (hp : VaultValid p) : VaultValid q := by
  induction path with
  | refl => exact hp
  | tail _ step ih =>
    cases step with
    | @apply q r h =>
      cases r with
      | Ok r => exact (change_conserves h).1
      | Err _ => exact ih

end LeanDeFi
