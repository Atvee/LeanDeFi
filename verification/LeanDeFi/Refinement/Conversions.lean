import LeanDeFi.Refinement.Wide
import Mathlib.Tactic.IntervalCases

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- Rust's signed cast is exact on the nonnegative half of the i128 register. -/
theorem signed_cast_exact (x : I128) (hn : 0 ≤ x.val) :
    (IScalar.hcast .U128 x).val = x.val.toNat := by
  have hi := x.hBounds.2
  rw [IScalarTy.I128_numBits_eq] at hi
  rw [IScalar.hcast_val_eq, UScalarTy.U128_numBits_eq, Int.emod_eq_of_lt hn (by omega)]

/-- Negative values and positive values above u64::MAX are distinct rejections. -/
theorem unsigned_refines (x : I128) :
    Delivers (Ledger.unsigned x) (unsignedSpec x.val) := by
  simp only [Ledger.unsigned, lift, Aeneas.Std.bind_ok, unsignedSpec]
  by_cases neg : x.val < 0
  · rw [ite_eq_left (show x < 0#i128 from neg), ite_eq_left neg]
    rfl
  rw [ite_eq_right (show ¬ x < 0#i128 from neg), ite_eq_right neg]
  have h := narrow_refines (IScalar.hcast .U128 x)
  rw [signed_cast_exact x (by omega)] at h
  exact h

/-- Check the finite Rust table against exponentiation in ℕ. Each branch
    reduces in the kernel, including the last (default) branch at 19. -/
theorem power10_exact (d : U8) (hd : d.val ≤ 19) :
    ∃ v : U64, Ledger.power10 d = ok v ∧ v.val = 10 ^ d.val := by
  have table (n : Nat) (h : n ≤ 19) :
      ∃ v : U64, Ledger.power10 (UScalar.ofNatCore (ty := .U8) n
        (by rw [UScalarTy.U8_numBits_eq]; omega)) = ok v ∧ v.val = 10 ^ n := by
    interval_cases n <;> exact ⟨_, rfl, rfl⟩
  exact table d.val hd

/-- There is no overflow policy on the exponent difference. Both input
    exponents are checked even when the amount is zero or the units coincide. -/
theorem rescale_refines (v : U64) (src dst : U8) (mode : Ledger.Round) :
    Delivers (Ledger.rescale v src dst mode)
      (rescaleSpec v.val src.val dst.val (roundsUp mode)) := by
  unfold Ledger.rescale rescaleSpec
  by_cases hs : 19 < src.val
  · rw [ite_eq_left (show src > 19#u8 from hs), ite_eq_left hs]
    rfl
  rw [ite_eq_right (show ¬ src > 19#u8 from hs), ite_eq_right hs]
  by_cases ht : 19 < dst.val
  · rw [ite_eq_left (show dst > 19#u8 from ht), ite_eq_left ht]
    rfl
  rw [ite_eq_right (show ¬ dst > 19#u8 from ht), ite_eq_right ht]
  obtain ⟨num, hn, en⟩ := power10_exact dst (by omega)
  obtain ⟨den, hd, ed⟩ := power10_exact src (by omega)
  simp only [hn, hd, Aeneas.Std.bind_ok]
  rw [← en, ← ed]
  exact mul_div_refines v num den mode

end LeanDeFi
