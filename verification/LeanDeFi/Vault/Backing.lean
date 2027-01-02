import LeanDeFi.Vault.History

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- The unit of the conversion remainder is the denominator used by the quote. -/
def priceUnit (a s : Nat) : VaultRequest → Nat
  | .deposit _ | .withdraw _ => a
  | .mint _ | .redeem _ => s

/-- The change in backing is represented by two cross products. An empty
    result has a zero residual but has no defined exchange rate. -/
def BoundedSpread (a s cap : Nat) : VaultResult → Prop
  | .changed x t _ _ => a * t ≤ x * s ∧ x * s < a * t + cap
  | _ => True

/-- Separate pricing from bookkeeping. On withdrawal restore the subtracted
    legs using the guards before cancelling common terms. -/
theorem book_spread (a s u v cap : Nat) (inc : Bool)
    (legs : if inc then v * a ≤ u * s ∧ u * s < v * a + cap
            else u * s ≤ v * a ∧ v * a < u * s + cap) :
    BoundedSpread a s cap (book a s u v inc) := by
  cases inc with
  | true =>
    change v * a ≤ u * s ∧ u * s < v * a + cap at legs
    simp only [book, closeTotals, ↓reduceIte]
    split_ifs <;> try exact True.intro
    change a * (s + v) ≤ (a + u) * s ∧ (a + u) * s < a * (s + v) + cap
    rw [Nat.mul_add, Nat.add_mul, Nat.mul_comm a v]
    omega
  | false =>
    change u * s ≤ v * a ∧ v * a < u * s + cap at legs
    simp only [book, closeTotals, Bool.false_eq_true, ↓reduceIte]
    split_ifs <;> try exact True.intro
    have l : (a - u) * s + u * s = a * s := by
      rw [← Nat.add_mul, Nat.sub_add_cancel (by omega : u ≤ a)]
    have r : a * (s - v) + v * a = a * s := by
      rw [Nat.mul_comm v a, ← Nat.mul_add, Nat.sub_add_cancel (by omega : v ≤ s)]
    change a * (s - v) ≤ (a - u) * s ∧ (a - u) * s < a * (s - v) + cap
    omega

/-- All four price directions leave the residual on the same side of zero. -/
theorem vault_spread {a s : Nat} (ha : 0 < a) (hs : 0 < s) (q : VaultRequest) :
    BoundedSpread a s (priceUnit a s q) (vaultSpec a s q) := by
  cases q with
  | deposit u =>
    simp only [vaultSpec, priceUnit, vaultPrice, fit, Nat.ne_of_gt ha, Bool.false_eq_true, ↓reduceIte]
    split_ifs <;> try exact True.intro
    apply book_spread a s u (u * s / a) a true
    simpa only [↓reduceIte, Nat.add_mul, Nat.one_mul] using floor_bounds (u * s) a ha
  | mint v =>
    simp only [vaultSpec, priceUnit, vaultPrice, fit, Nat.ne_of_gt hs, ↓reduceIte]
    split_ifs <;> try exact True.intro
    exact book_spread a s (roundUp (v * a) s) v s true (ceil_bounds (v * a) s hs)
  | withdraw u =>
    simp only [vaultSpec, priceUnit, vaultPrice, fit, Nat.ne_of_gt ha, ↓reduceIte]
    split_ifs <;> try exact True.intro
    exact book_spread a s u (roundUp (u * s) a) a false (ceil_bounds (u * s) a ha)
  | redeem v =>
    simp only [vaultSpec, priceUnit, vaultPrice, fit, Nat.ne_of_gt hs, Bool.false_eq_true, ↓reduceIte]
    split_ifs <;> try exact True.intro
    apply book_spread a s (v * a / s) v s false
    simpa only [Bool.false_eq_true, ↓reduceIte, Nat.add_mul, Nat.one_mul] using
      floor_bounds (v * a) s hs

/-- Directly about a change returned by the translated Rust vault. -/
theorem change_spread {p : Ledger.Vault} {q : Ledger.Action} {r : Ledger.Change}
    (ha : 0 < p.assets.val) (hs : 0 < p.shares.val)
    (hr : Ledger.vault.Vault.apply p q = ok (.Ok r)) :
    p.assets.val * r.next.shares.val ≤ r.next.assets.val * p.shares.val ∧
    r.next.assets.val * p.shares.val <
      p.assets.val * r.next.shares.val + priceUnit p.assets.val p.shares.val (request q) := by
  have h := apply_refines p q
  have law := vault_spread ha hs (request q)
  rw [hr] at h
  cases e : vaultSpec p.assets.val p.shares.val (request q) with
  | invalid | dust | overflow | insufficient =>
    simp only [e, Books] at h
    cases Result.ok_injective h
  | changed a s u v =>
    rw [e] at h law
    obtain ⟨w, hw, ea, es, _, _⟩ := h
    have eq := Result.ok_injective hw
    cases eq
    rw [← ea, ← es] at law
    exact law

end LeanDeFi
