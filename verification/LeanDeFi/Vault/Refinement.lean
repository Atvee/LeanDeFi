import LeanDeFi.Specifications.Vault
import LeanDeFi.Refinement.Ledger
import LeanDeFi.Refinement.Wide

open Aeneas Aeneas.Std Result

namespace LeanDeFi

abbrev PriceResult := core.result.Result U64 Ledger.VaultError
abbrev ChangeResult := core.result.Result Ledger.Change Ledger.VaultError

def Prices (run : Result PriceResult) : Option Nat → Prop
  | none => run = ok (.Err .Overflow)
  | some n => ∃ y : U64, run = ok (.Ok y) ∧ y.val = n

def Books (run : Result ChangeResult) : VaultResult → Prop
  | .invalid => run = ok (.Err .InvalidTotals)
  | .dust => run = ok (.Err .Dust)
  | .insufficient => run = ok (.Err .Insufficient)
  | .overflow => run = ok (.Err .Overflow)
  | .changed a s u v => ∃ r : Ledger.Change, run = ok (.Ok r) ∧
      r.next.assets.val = a ∧ r.next.shares.val = s ∧ r.assets.val = u ∧ r.shares.val = v

/-- Initialization excludes either one-sided state, even after rounding an exit. -/
theorem from_totals_refines (a s : U64) :
    if (a.val = 0 ↔ s.val = 0) then
      Ledger.vault.Vault.from_totals a s = ok (.Ok ⟨a, s⟩)
    else Ledger.vault.Vault.from_totals a s = ok (.Err .InvalidTotals) := by
  have za : a = 0#u64 ↔ a.val = 0 := UScalar.eq_equiv a (0#u64)
  have zs : s = 0#u64 ↔ s.val = 0 := UScalar.eq_equiv s (0#u64)
  by_cases ha : a.val = 0 <;> by_cases hs : s.val = 0 <;>
    simp [Ledger.vault.Vault.from_totals, bne_iff_ne, Ne, za, zs, ha, hs]

theorem totals_refines (p : Ledger.Vault) :
    Ledger.vault.Vault.totals p = ok (p.assets, p.shares) := by rfl

/-- Empty conversion returns the input. Otherwise only a rounded value above
    the word bound can fail, since the denominator is then strictly positive. -/
theorem price_refines (n num den : U64) (r : Ledger.Round) :
    Prices (Ledger.vault.price n num den r)
      (vaultPrice n.val num.val den.val (roundsUp r)) := by
  have z : den = 0#u64 ↔ den.val = 0 := UScalar.eq_equiv den (0#u64)
  unfold Ledger.vault.price vaultPrice
  by_cases zero : den.val = 0
  · rw [ite_eq_left (z.mpr zero), ite_eq_left zero]
    exact ⟨n, rfl, rfl⟩
  rw [ite_eq_right (mt z.mp zero), ite_eq_right zero]
  have h := mul_div_refines n num den r
  rw [mulDivSpec, ite_eq_right zero, bounded] at h
  unfold fit
  by_cases fits : (if roundsUp r then roundUp (n.val * num.val) den.val else n.val * num.val / den.val) ≤ limit
  · rw [ite_eq_left fits] at h ⊢
    obtain ⟨w, hw, ew⟩ := h
    exact ⟨w, by simp [hw], ew⟩
  · rw [ite_eq_right fits] at h ⊢
    change Ledger.mul_div n num den r = ok (.Err .Overflow) at h
    simp [h, Prices]

theorem to_assets_refines (p : Ledger.Vault) (n : U64) (r : Ledger.Round) :
    Prices (Ledger.vault.Vault.to_assets p n r)
      (vaultPrice n.val p.assets.val p.shares.val (roundsUp r)) :=
  price_refines n p.assets p.shares r

theorem to_shares_refines (p : Ledger.Vault) (n : U64) (r : Ledger.Round) :
    Prices (Ledger.vault.Vault.to_shares p n r)
      (vaultPrice n.val p.shares.val p.assets.val (roundsUp r)) :=
  price_refines n p.shares p.assets r

theorem close_refines (a s u v : U64) :
    Books (Ledger.vault.close a s u v) (closeTotals a.val s.val u.val v.val) := by
  have h := from_totals_refines a s
  unfold closeTotals
  by_cases good : a.val = 0 ↔ s.val = 0
  · rw [ite_eq_left good] at h ⊢
    exact ⟨⟨⟨a, s⟩, u, v⟩, by simp [Ledger.vault.close, h], rfl, rfl, rfl, rfl⟩
  · rw [ite_eq_right good] at h ⊢
    simp [Ledger.vault.close, h, Books]

/-- The two balances move in the same direction. A bad residual state rejects
    even if both subtractions were representable. -/
theorem book_refines (p : Ledger.Vault) (u v : U64) (incoming : Bool) :
    Books (Ledger.vault.book p u v incoming)
      (book p.assets.val p.shares.val u.val v.val incoming) := by
  unfold Ledger.vault.book book
  have zu : u = 0#u64 ↔ u.val = 0 := UScalar.eq_equiv u (0#u64)
  have zv : v = 0#u64 ↔ v.val = 0 := UScalar.eq_equiv v (0#u64)
  by_cases hu : u.val = 0
  · rw [ite_eq_left (zu.mpr hu), ite_eq_left (Or.inl hu)]
    rfl
  rw [ite_eq_right (mt zu.mp hu)]
  by_cases hv : v.val = 0
  · rw [ite_eq_left (zv.mpr hv), ite_eq_left (Or.inr hv)]
    rfl
  rw [ite_eq_right (mt zv.mp hv), ite_eq_right (not_or.mpr ⟨hu, hv⟩)]
  cases incoming with
  | true =>
    simp only [↓reduceIte]
    have h := issue_pair p.assets p.shares u v
    by_cases cap : p.assets.val + u.val ≤ limit ∧ p.shares.val + v.val ≤ limit
    · rw [ite_eq_left cap] at h ⊢
      obtain ⟨a, s, hr, ea, es⟩ := h
      simp only [hr, Aeneas.Std.bind_ok, ← ea, ← es]
      exact close_refines a s u v
    · rw [ite_eq_right cap] at h ⊢
      simp [h, Books]
  | false =>
    simp only [Bool.false_eq_true, ↓reduceIte]
    have ha := debit_refines p.assets u
    have hs := debit_refines p.shares v
    unfold debitSpec at ha hs
    by_cases x : u.val ≤ p.assets.val
    · rw [ite_eq_left x] at ha
      obtain ⟨a, hr, ea⟩ := accepted ha
      by_cases y : v.val ≤ p.shares.val
      · rw [ite_eq_left y] at hs
        obtain ⟨s, ht, es⟩ := accepted hs
        rw [ite_eq_left (And.intro x y)]
        simp only [hr, ht, Aeneas.Std.bind_ok, ← ea, ← es]
        exact close_refines a s u v
      · rw [ite_eq_right y] at hs
        simp [hr, refused hs, y, Books]
    · rw [ite_eq_right x] at ha
      simp [refused ha, x, Books]

def request : Ledger.Action → VaultRequest
  | .Deposit u => .deposit u.val
  | .Mint v => .mint v.val
  | .Withdraw u => .withdraw u.val
  | .Redeem v => .redeem v.val

theorem assets_known (p : Ledger.Vault) (u : U64) (incoming : Bool)
    {run : Result PriceResult} {v : Option Nat} (h : Prices run v) :
    Books (do let y ← run; Ledger.vault.priced p (.Ok u) y incoming)
      (pricedBook p.assets.val p.shares.val (some u.val) v incoming) := by
  cases v with
  | none =>
    change run = ok (.Err .Overflow) at h
    simp only [h, Aeneas.Std.bind_ok]
    rfl
  | some n =>
    obtain ⟨w, hw, ew⟩ := h
    simp only [hw, ← ew, Aeneas.Std.bind_ok]
    exact book_refines p u w incoming

theorem shares_known (p : Ledger.Vault) (v : U64) (incoming : Bool)
    {run : Result PriceResult} {u : Option Nat} (h : Prices run u) :
    Books (do let x ← run; Ledger.vault.priced p x (.Ok v) incoming)
      (pricedBook p.assets.val p.shares.val u (some v.val) incoming) := by
  cases u with
  | none =>
    change run = ok (.Err .Overflow) at h
    simp only [h, Aeneas.Std.bind_ok]
    rfl
  | some n =>
    obtain ⟨w, hw, ew⟩ := h
    simp only [hw, ← ew, Aeneas.Std.bind_ok]
    exact book_refines p w v incoming

/-- The four action constructors select the asset leg, rounding and direction.
    Include the guard preceding conversion on each outgoing request. -/
theorem apply_refines (p : Ledger.Vault) (action : Ledger.Action) :
    Books (Ledger.vault.Vault.apply p action)
      (vaultSpec p.assets.val p.shares.val (request action)) := by
  cases action with
  | Deposit u => exact assets_known p u true (to_shares_refines p u .Down)
  | Mint v => exact shares_known p v true (to_assets_refines p v .Up)
  | Withdraw u =>
    simp only [Ledger.vault.Vault.apply, request, vaultSpec]
    by_cases over : p.assets.val < u.val
    · rw [ite_eq_left (show u > p.assets from over), ite_eq_left over]
      rfl
    rw [ite_eq_right (show ¬ u > p.assets from over), ite_eq_right over]
    exact assets_known p u false (to_shares_refines p u .Up)
  | Redeem v =>
    simp only [Ledger.vault.Vault.apply, request, vaultSpec]
    by_cases over : p.shares.val < v.val
    · rw [ite_eq_left (show v > p.shares from over), ite_eq_left over]
      rfl
    rw [ite_eq_right (show ¬ v > p.shares from over), ite_eq_right over]
    exact shares_known p v false (to_assets_refines p v .Down)

end LeanDeFi
