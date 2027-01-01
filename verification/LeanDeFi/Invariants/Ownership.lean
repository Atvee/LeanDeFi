import LeanDeFi.Specifications.Ownership

namespace LeanDeFi

/-- A replacement exchanges exactly one term in the sum, including at the last slot. -/
theorem replace_sum {xs : List Nat} {i old : Nat} (h : xs[i]? = some old) (v : Nat) :
    (xs.set i v).sum + old = xs.sum + v := by
  induction xs generalizing i with
  | nil => simp at h
  | cons a xs ih =>
    cases i with
    | zero =>
      simp at h
      simp [List.set]
      omega
    | succ i =>
      have tail : xs[i]? = some old := by simpa using h
      have step := ih tail
      simp [List.set]
      omega

/-- The owner must exist. A burn must fit their own balance, and all other
    slots are unchanged, even if they could have funded the same burn. -/
theorem post_local {xs ys : List Nat} {i n : Nat} {mint : Bool}
    (h : postSpec xs i n mint = .recorded ys) :
    ∃ old next, xs[i]? = some old ∧ ys[i]? = some next ∧
      (if mint then next = old + n else old = next + n) ∧
      (∀ j, j ≠ i → ys[j]? = xs[j]?) ∧ ys.sum + old = xs.sum + next := by
  unfold postSpec at h
  cases he : xs[i]? with
  | none => simp [he] at h
  | some old =>
    rw [he] at h
    have hi : i < xs.length := by
      by_contra bad
      rw [List.getElem?_eq_none (by omega : xs.length ≤ i)] at he
      contradiction
    cases mint with
    | true =>
      simp only [↓reduceIte] at h
      split at h
      · cases h
        refine ⟨old, old + n, he, ?_, rfl, ?_, replace_sum he _⟩
        · simp [List.getElem?_set, hi]
        · intro j hj
          simp [List.getElem?_set, hj, Ne.symm hj]
      · contradiction
    | false =>
      simp only [Bool.false_eq_true, ↓reduceIte] at h
      split at h
      next enough =>
        cases h
        refine ⟨old, old - n, he, ?_, (Nat.sub_add_cancel enough).symm, ?_, replace_sum he _⟩
        · simp [List.getElem?_set, hi]
        · intro j hj
          simp [List.getElem?_set, hj, Ne.symm hj]
      next => contradiction

/-- The locked amount stays outside the list and is never a funding source. -/
theorem post_reconciles {xs ys : List Nat} {i n s t locked : Nat} {mint : Bool}
    (before : Reconciles xs locked s) (h : postSpec xs i n mint = .recorded ys)
    (delta : if mint then t = s + n else s = t + n) : Reconciles ys locked t := by
  obtain ⟨_, _, _, _, amount, _, total⟩ := post_local h
  unfold Reconciles at before ⊢
  cases mint <;> simp at amount delta <;> omega

end LeanDeFi
