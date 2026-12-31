import LeanDeFi.Generated.Ledger
import LeanDeFi.Specifications.Wide

open Aeneas Aeneas.Std Result

namespace LeanDeFi

def roundsUp : Ledger.Round → Bool
  | .Down => false
  | .Up => true

/-- Every outcome requires normal execution, including each distinct Rust error. -/
def Delivers (p : Result (core.result.Result U64 Ledger.Error)) : Outcome → Prop
  | .value n => ∃ v : U64, p = ok (.Ok v) ∧ v.val = n
  | .overflow => p = ok (.Err .Overflow)
  | .zeroDivisor => p = ok (.Err .ZeroDivisor)
  | .invalidRate => p = ok (.Err .InvalidRate)
  | .invalidScale => p = ok (.Err .InvalidScale)
  | .negative => p = ok (.Err .Negative)

/-- Zero extension is exact across the two unsigned widths. -/
theorem widen_exact (a : U64) : (UScalar.cast .U128 a).val = a.val :=
  UScalar.cast_val_mod_pow_greater_numBits_eq .U128 a (by decide)

/-- Failure of the checked product is impossible for widened u64 operands. -/
theorem widened_product (a b : U64) :
    ∃ z : U128, U128.checked_mul (UScalar.cast .U128 a) (UScalar.cast .U128 b) = some z ∧
      z.val = a.val * b.val := by
  have h := U128.checked_mul_bv_spec (UScalar.cast .U128 a) (UScalar.cast .U128 b)
  cases e : U128.checked_mul (UScalar.cast .U128 a) (UScalar.cast .U128 b) with
  | none =>
    rw [e] at h
    have big : U128.max < a.val * b.val := by simpa only [widen_exact] using h
    have small := wide_product_fits (x := a.val) (y := b.val) a.hBounds b.hBounds
    rw [U128.max_eq] at big
    omega
  | some z =>
    rw [e] at h
    exact ⟨z, rfl, by simpa only [widen_exact] using h.2.1⟩

/-- Division and remainder reject exactly the same inputs. -/
theorem divrem_agree (p d : U128) :
    (d.val = 0 ∧ U128.checked_div p d = none ∧ U128.checked_rem p d = none) ∨
    (d.val ≠ 0 ∧ ∃ q r, U128.checked_div p d = some q ∧ U128.checked_rem p d = some r ∧
      q.val = p.val / d.val ∧ r.val = p.val % d.val) := by
  have hd := U128.checked_div_bv_spec p d
  have hr := U128.checked_rem_bv_spec p d
  cases eq : U128.checked_div p d <;> cases er : U128.checked_rem p d <;>
    rw [eq] at hd <;> rw [er] at hr
  · exact Or.inl ⟨hd, rfl, rfl⟩
  · exact False.elim (hr.1 hd)
  · exact False.elim (hd.1 hr)
  · exact Or.inr ⟨hd.1, _, _, rfl, rfl, hd.2.1, hr.2.1⟩

/-- The guard is checked before a narrowing cast, so no high bits are silently lost. -/
theorem narrow_refines (x : U128) :
    Delivers (Ledger.narrow x) (bounded x.val) := by
  have hm : (UScalar.cast .U128 core.num.U64.MAX).val = limit := by
    rw [widen_exact]
    rfl
  simp only [Ledger.narrow, lift, Aeneas.Std.bind_ok]
  by_cases h : x.val ≤ limit
  · have hg : ¬ x > UScalar.cast .U128 core.num.U64.MAX := by
      change ¬ (UScalar.cast .U128 core.num.U64.MAX).val < x.val
      rw [hm]
      omega
    rw [ite_eq_right hg, bounded, ite_eq_left h]
    have hb : x.val < 2^UScalarTy.U64.numBits := by
      rw [UScalarTy.U64_numBits_eq]
      unfold limit at h
      omega
    exact ⟨UScalar.cast .U64 x, rfl, UScalar.cast_val_mod_pow_of_inBounds_eq .U64 x hb⟩
  · have hg : x > UScalar.cast .U128 core.num.U64.MAX := by
      change (UScalar.cast .U128 core.num.U64.MAX).val < x.val
      rw [hm]
      omega
    rw [ite_eq_left hg, bounded, ite_eq_right h]
    rfl

/-- A failed increment at width 128 also exceeds the narrower output bound. -/
theorem finish_refines (q r : U128) (mode : Ledger.Round) :
    Delivers (Ledger.finish q r mode)
      (bounded (if roundsUp mode then q.val + (if r.val = 0 then 0 else 1) else q.val)) := by
  cases mode with
  | Down => exact narrow_refines q
  | Up =>
    have hz : r = 0#u128 ↔ r.val = 0 := UScalar.eq_equiv r (0#u128)
    simp only [Ledger.finish, roundsUp, lift, Aeneas.Std.bind_ok, hz, ↓reduceIte]
    by_cases h : r.val = 0
    · simp only [h, ↓reduceIte, Nat.add_zero]
      exact narrow_refines q
    · simp only [h, ↓reduceIte]
      have hs := U128.checked_add_bv_spec q 1#u128
      cases eq : U128.checked_add q 1#u128 with
      | none =>
        rw [eq] at hs
        have hm : U128.max < q.val + 1 := hs
        rw [U128.max_eq] at hm
        have big : ¬ q.val + 1 ≤ limit := by unfold limit; omega
        rw [bounded, ite_eq_right big]
        rfl
      | some z =>
        rw [eq] at hs
        have ez : z.val = q.val + 1 := hs.2.1
        rw [← ez]
        exact narrow_refines z

/-- The public Rust entry point agrees for all three registers and both modes.
    No input-size or nonzero-divisor hypothesis is needed. -/
theorem mul_div_refines (a b d : U64) (mode : Ledger.Round) :
    Delivers (Ledger.mul_div a b d mode) (mulDivSpec a.val b.val d.val (roundsUp mode)) := by
  obtain ⟨p, hp, ep⟩ := widened_product a b
  simp only [Ledger.mul_div, lift, Aeneas.Std.bind_ok, hp]
  rcases divrem_agree p (UScalar.cast .U128 d) with ⟨hz, hq, _⟩ | ⟨hn, q, r, hq, hr, eq, er⟩
  · rw [widen_exact] at hz
    simp only [hq, mulDivSpec, hz, ↓reduceIte]
    rfl
  · rw [widen_exact] at hn
    rw [widen_exact, ep] at eq er
    simp only [hq, hr, mulDivSpec, hn, ↓reduceIte]
    have h := finish_refines q r mode
    rw [eq, er] at h
    exact h

theorem ceil_div_refines (n d : U64) :
    Delivers (Ledger.ceil_div n d) (mulDivSpec n.val 1 d.val true) :=
  mul_div_refines n (1#u64) d .Up

theorem fixed_mul_refines (a b : U64) (mode : Ledger.Round) :
    Delivers (Ledger.fixed_mul a b mode) (mulDivSpec a.val b.val 1000000000 (roundsUp mode)) := by
  unfold Ledger.fixed_mul Ledger.SCALE
  exact mul_div_refines a b (1000000000#u64) mode

theorem fixed_div_refines (a b : U64) (mode : Ledger.Round) :
    Delivers (Ledger.fixed_div a b mode) (mulDivSpec a.val 1000000000 b.val (roundsUp mode)) := by
  unfold Ledger.fixed_div Ledger.SCALE
  exact mul_div_refines a (1000000000#u64) b mode

theorem bps_refines (a r : U64) (mode : Ledger.Round) :
    Delivers (Ledger.bps a r mode) (rateSpec a.val r.val 10000 (roundsUp mode)) := by
  unfold Ledger.bps rateSpec
  by_cases h : r > 10000#u64
  · have bad : 10000 < r.val := h
    rw [ite_eq_left h, ite_eq_left bad]
    rfl
  · have good : ¬ 10000 < r.val := h
    rw [ite_eq_right h, ite_eq_right good]
    exact mul_div_refines a r (10000#u64) mode

theorem percent_refines (a r : U64) (mode : Ledger.Round) :
    Delivers (Ledger.percent a r mode) (rateSpec a.val r.val 100 (roundsUp mode)) := by
  unfold Ledger.percent rateSpec
  by_cases h : r > 100#u64
  · have bad : 100 < r.val := h
    rw [ite_eq_left h, ite_eq_left bad]
    rfl
  · have good : ¬ 100 < r.val := h
    rw [ite_eq_right h, ite_eq_right good]
    exact mul_div_refines a r (100#u64) mode

end LeanDeFi
