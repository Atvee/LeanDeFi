import LeanDeFi.Invariants.Ownership
import LeanDeFi.Specifications.ShareTransfer

namespace LeanDeFi

/-- A successful debit and credit cancel in the sum. Self-transfers cancel
    at the touched slot too. Every other slot is unchanged by both legs. -/
theorem share_transfer_effects {xs ys : List Nat} {src dst n : Nat}
    (h : shareTransferSpec xs src dst n = .recorded ys) :
    ShareEffects xs ys src dst n := by
  unfold shareTransferSpec at h
  split at h
  · contradiction
  cases debit : postSpec xs src n false with
  | unknown | capacity | insufficient => simp [debit] at h
  | recorded mid =>
    simp only [debit] at h
    obtain ⟨a,b,ha,hb,down,others₁,sum₁⟩ := post_local debit
    obtain ⟨c,d,hc,hd,up,others₂,sum₂⟩ := post_local h
    change a = b + n at down
    change d = c + n at up
    refine ⟨by omega, ⟨a, ha, by omega⟩, ?_, ?_⟩
    · intro k ks kd
      exact (others₂ k kd).trans (others₁ k ks)
    · split
      next eq =>
        subst dst
        have same := Option.some.inj (hb.symm.trans hc)
        have cancel : d = a := by omega
        apply List.ext_getElem?
        intro k
        by_cases hk : k = src
        · subst k
          rw [hd, ha, cancel]
        · exact (others₂ k hk).trans (others₁ k hk)
      next ne =>
        exact ⟨⟨a,b,ha,(others₂ src ne).trans hb,down⟩,
          ⟨c,d,(others₁ dst (Ne.symm ne)).symm.trans hc,hd,up⟩⟩

/-- A reconciled bounded supply leaves room to credit any amount already
    debited, including a debit from the recipient itself. -/
theorem share_transfer_admitted {xs : List Nat} {src dst n : Nat}
    (bound : xs.sum ≤ limit) (known : dst < xs.length)
    (funded : ∃ a, xs[src]? = some a ∧ n ≤ a) :
    ∃ ys, shareTransferSpec xs src dst n = .recorded ys := by
  obtain ⟨a, hit, funds⟩ := funded
  let mid := xs.set src (a - n)
  have debit : postSpec xs src n false = .recorded mid := by
    simp [postSpec, hit, funds, mid]
  have total : mid.sum + a = xs.sum + (a - n) := replace_sum hit _
  have hi : dst < mid.length := by simpa [mid] using known
  have dest : mid[dst]? = some mid[dst] := List.getElem?_eq_getElem hi
  have part := replace_sum dest 0
  have fits : mid[dst] + n ≤ limit := by omega
  refine ⟨mid.set dst (mid[dst] + n), ?_⟩
  rw [shareTransferSpec, ite_eq_right (Nat.not_le.mpr known), debit]
  change postSpec mid dst n true = _
  simp only [postSpec, dest, ↓reduceIte, ite_eq_left fits]

/-- No transfer of zero units changes even the endpoint balances. -/
theorem transfer_zero_identity {xs ys : List Nat} {src dst : Nat}
    (h : shareTransferSpec xs src dst 0 = .recorded ys) : ys = xs := by
  obtain ⟨_, _, other, legs⟩ := share_transfer_effects h
  split at legs
  · exact legs
  obtain ⟨⟨a,b,ha,hb,ab⟩, ⟨c,d,hc,hd,cd⟩⟩ := legs
  apply List.ext_getElem?
  intro i
  by_cases x : i = src
  · subst i
    rw [ha, hb, ab, Nat.add_zero]
  by_cases y : i = dst
  · subst i
    rw [hc, hd, cd, Nat.add_zero]
  exact other i x y

end LeanDeFi
