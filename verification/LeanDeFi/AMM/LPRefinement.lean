import LeanDeFi.AMM.Liquidity
import LeanDeFi.Specifications.LP
import LeanDeFi.AMM.Cost

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- A financial error is a normal return, never an execution failure. -/
abbrev LPResult := core.result.Result (Ledger.Pool × U64 × U64) Ledger.PoolError

def ReturnsLP (p : Ledger.Pool) (run : Result LPResult) : Liquidity → Prop
  | .dust => run = ok (.Err .Dust)
  | .insufficient => run = ok (.Err .Insufficient)
  | .capacity => run = ok (.Err .Capacity)
  | .slippage => run = ok (.Err .Slippage)
  | .moved x y t a b => ∃ (q : Ledger.Pool) (dx dy : U64),
      run = ok (.Ok (q, dx, dy)) ∧ q.x.val = x ∧ q.y.val = y ∧ q.shares.val = t ∧
      q.fee = p.fee ∧ dx.val = a ∧ dy.val = b

/-- A proportional burn below total supply always fits the reserve width. -/
theorem payout_leg (x b s : U64) (hb : b.val < s.val) :
    ∃ d : U64, Ledger.mul_div x b s .Down = ok (.Ok d) ∧
      d.val = x.val * b.val / s.val ∧ d.val ≤ x.val := by
  have hs : 0 < s.val := by omega
  have h := mul_div_refines x b s .Down
  rw [mulDivSpec, ite_eq_right (Nat.ne_of_gt hs)] at h
  change Delivers _ (bounded (x.val * b.val / s.val)) at h
  have le : x.val * b.val / s.val ≤ x.val := by
    have hm := Nat.mul_le_mul_left x.val (Nat.le_of_lt hb)
    exact le_trans (Nat.div_le_div_right hm) (by rw [Nat.mul_div_cancel _ hs])
  have hi : x.val < 2^64 := x.hBounds
  rw [bounded, ite_eq_left (show x.val * b.val / s.val ≤ limit by unfold limit; omega)] at h
  obtain ⟨d, hd, ed⟩ := h
  exact ⟨d, hd, ed, by omega⟩

/-- Check all withdrawals, including zero legs and attempts to burn the locked share. -/
theorem withdraw_refines (p : Ledger.Pool) (b : U64) :
    ReturnsLP p (Ledger.pool.Pool.withdraw p b)
      (withdrawSpec p.x.val p.y.val p.shares.val b.val) := by
  unfold Ledger.pool.Pool.withdraw withdrawSpec
  have bz : b = 0#u64 ↔ b.val = 0 := UScalar.eq_equiv b (0#u64)
  by_cases zero : b.val = 0
  · rw [ite_eq_left (bz.mpr zero), ite_eq_left zero]
    rfl
  rw [ite_eq_right (mt bz.mp zero), ite_eq_right zero]
  by_cases locked : p.shares.val ≤ b.val
  · rw [ite_eq_left (show b ≥ p.shares from locked), ite_eq_left locked]
    rfl
  rw [ite_eq_right (show ¬ b ≥ p.shares from locked), ite_eq_right locked]
  obtain ⟨dx, hx, ex, bx⟩ := payout_leg p.x b p.shares (by omega)
  obtain ⟨dy, hy, ey, by'⟩ := payout_leg p.y b p.shares (by omega)
  simp only [hx, hy, Aeneas.Std.bind_ok, ← ex, ← ey]
  have zx : dx = 0#u64 ↔ dx.val = 0 := UScalar.eq_equiv dx (0#u64)
  have zy : dy = 0#u64 ↔ dy.val = 0 := UScalar.eq_equiv dy (0#u64)
  by_cases dustX : dx.val = 0
  · rw [ite_eq_left (zx.mpr dustX), ite_eq_left dustX]
    rfl
  rw [ite_eq_right (mt zx.mp dustX), ite_eq_right dustX]
  by_cases dustY : dy.val = 0
  · rw [ite_eq_left (zy.mpr dustY), ite_eq_left dustY]
    rfl
  rw [ite_eq_right (mt zy.mp dustY), ite_eq_right dustY]
  have hs := debit_refines p.shares b
  have ha := debit_refines p.x dx
  have hc := debit_refines p.y dy
  rw [debitSpec, ite_eq_left (by omega : b.val ≤ p.shares.val)] at hs
  rw [debitSpec, ite_eq_left bx] at ha
  rw [debitSpec, ite_eq_left by'] at hc
  obtain ⟨t, ht, et⟩ := accepted hs
  obtain ⟨a, he, ea⟩ := accepted ha
  obtain ⟨c, hf, ec⟩ := accepted hc
  simp only [ht, he, hf, Aeneas.Std.bind_ok]
  exact ⟨_, dx, dy, rfl, ea, ec, et, rfl, rfl, rfl⟩

/-- Paired reserve credits commit both legs iff both sums fit. -/
theorem issue_pair (x y dx dy : U64) :
    if x.val + dx.val ≤ limit ∧ y.val + dy.val ≤ limit then
      ∃ a b : U64, Ledger.issue x y dx dy = ok (some (a, b)) ∧
        a.val = x.val + dx.val ∧ b.val = y.val + dy.val
    else Ledger.issue x y dx dy = ok none := by
  have ex := credit_refines x dx
  have ey := credit_refines y dy
  unfold creditSpec fit at ex ey
  by_cases hx : x.val + dx.val ≤ limit
  · rw [ite_eq_left hx] at ex
    obtain ⟨a, ha, ea⟩ := accepted ex
    by_cases hy : y.val + dy.val ≤ limit
    · rw [ite_eq_left hy] at ey
      obtain ⟨b, hb, eb⟩ := accepted ey
      rw [ite_eq_left (And.intro hx hy)]
      exact ⟨a, b, by simp [Ledger.issue, ha, hb], ea, eb⟩
    · rw [ite_eq_right hy] at ey
      simp [hx, hy, Ledger.issue, ha, refused ey]
  · rw [ite_eq_right hx] at ex
    obtain ⟨r, hr, _⟩ := ey
    simp [hx, Ledger.issue, refused ex, hr]

/-- A mint uses both price widths, both inclusive user limits, and both reserve
    capacities, in that order after the supply check. -/
theorem deposit_refines (p : Ledger.Pool) (m mx my : U64) (hs : 0 < p.shares.val) :
    ReturnsLP p (Ledger.pool.Pool.deposit p m mx my)
      (depositSpec p.x.val p.y.val p.shares.val m.val mx.val my.val) := by
  unfold Ledger.pool.Pool.deposit depositSpec
  have mz : m = 0#u64 ↔ m.val = 0 := UScalar.eq_equiv m (0#u64)
  by_cases zero : m.val = 0
  · rw [ite_eq_left (mz.mpr zero), ite_eq_left zero]
    rfl
  rw [ite_eq_right (mt mz.mp zero), ite_eq_right zero]
  have ht := credit_refines p.shares m
  unfold creditSpec fit at ht
  by_cases cap : p.shares.val + m.val ≤ limit
  case neg =>
    rw [ite_eq_right cap] at ht
    simp only [ite_eq_right cap, refused ht, Aeneas.Std.bind_ok]
    rfl
  rw [ite_eq_left cap] at ht ⊢
  obtain ⟨t, ht, et⟩ := accepted ht
  have hx := divide_up p.x m p.shares hs
  have hy := divide_up p.y m p.shares hs
  by_cases cx : roundUp (p.x.val * m.val) p.shares.val ≤ limit
  case neg =>
    rw [bounded, ite_eq_right cx] at hx
    change Ledger.mul_div p.x m p.shares .Up = ok (.Err .Overflow) at hx
    simp only [ht, hx, Aeneas.Std.bind_ok, ite_eq_right cx]
    rfl
  rw [bounded, ite_eq_left cx] at hx
  obtain ⟨dx, hx, ex⟩ := hx
  by_cases cy : roundUp (p.y.val * m.val) p.shares.val ≤ limit
  case neg =>
    rw [bounded, ite_eq_right cy] at hy
    change Ledger.mul_div p.y m p.shares .Up = ok (.Err .Overflow) at hy
    simp only [ht, hx, hy, Aeneas.Std.bind_ok, ite_eq_left cx, ite_eq_right cy]
    rfl
  rw [bounded, ite_eq_left cy] at hy
  obtain ⟨dy, hy, ey⟩ := hy
  simp only [ht, hx, hy, Aeneas.Std.bind_ok, ite_eq_left cx, ite_eq_left cy]
  rw [← ex, ← ey, fundSpec]
  by_cases lx : mx.val < dx.val
  · rw [ite_eq_left (show dx > mx from lx), ite_eq_left lx]
    rfl
  rw [ite_eq_right (show ¬ dx > mx from lx), ite_eq_right lx]
  by_cases ly : my.val < dy.val
  · rw [ite_eq_left (show dy > my from ly), ite_eq_left ly]
    rfl
  rw [ite_eq_right (show ¬ dy > my from ly), ite_eq_right ly]
  have h := issue_pair p.x p.y dx dy
  by_cases fits : p.x.val + dx.val ≤ limit ∧ p.y.val + dy.val ≤ limit
  · rw [ite_eq_left fits] at h ⊢
    obtain ⟨a, b, hr, ea, eb⟩ := h
    simp only [hr, Aeneas.Std.bind_ok]
    exact ⟨_, dx, dy, rfl, ea, eb, et, rfl, rfl, rfl⟩
  · rw [ite_eq_right fits] at h ⊢
    simp only [h, Aeneas.Std.bind_ok]
    rfl

end LeanDeFi
