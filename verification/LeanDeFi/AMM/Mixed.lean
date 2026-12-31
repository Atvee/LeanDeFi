import LeanDeFi.AMM.History
import LeanDeFi.AMM.Settlement

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- Exact output retains a nonnegative surplus over the corresponding
    exact-input state. Both policies account for the same transfer legs. -/
theorem execute_balances {x y f a b g o p : Nat} (q : Request) (hx : 0 < x)
    (h : executeSpec x y f q = .filled a b g o p) :
    a = x + g ∧ b = y - o ∧ p = g - netInput g f ∧
    0 < o ∧ o ≤ quote x y (netInput g f) := by
  cases q with
  | input gross minOut =>
    simp only [executeSpec] at h
    cases he : inputSpec x y gross f minOut with
    | invalid | capacity | slippage | dust =>
      simp only [he, addGross] at h
      contradiction
    | filled u v amount fee =>
      rw [he] at h
      obtain ⟨_, _, ho, _, ea, eb, eo, ep⟩ := input_filled he
      cases h
      rw [eo] at ho ⊢
      exact ⟨ea, eb, ep, ho, le_rfl⟩
  | output want maxIn =>
    obtain ⟨_, _, ho, _, _, ea, eb, ep, cost⟩ := output_filled hx
      (show outputSpec x y want f maxIn = .filled a b g o p from h)
    exact ⟨ea, eb, ep, ho, (cost g).mp le_rfl⟩

def SoundChange (x y : Nat) (q : Nat × Nat) : Prop :=
  0 < q.1 ∧ 0 < q.2 ∧ x * y ≤ q.1 * q.2

theorem execute_valid (x y f : Nat) (q : Request) (hx : 0 < x) (hy : 0 < y) :
    SoundChange x y (commit (x, y) (executeSpec x y f q)) := by
  cases h : executeSpec x y f q with
  | invalid | capacity | dust | slippage => exact ⟨hx, hy, le_rfl⟩
  | filled a b g o p =>
    obtain ⟨ea, eb, _, _, bound⟩ := execute_balances q hx h
    have less := quote_lt x y (netInput g f) hx hy
    have base := product_nondecreasing x y g (netInput g f) hx hy (net_le g f)
    change 0 < a ∧ 0 < b ∧ x * y ≤ a * b
    rw [ea, eb]
    exact ⟨by omega, by omega, le_trans base (Nat.mul_le_mul_left _ (by omega))⟩

theorem commit_reverse (x y : Nat) (r : Receipt) :
    commit (x, y) (reverseReceipt r) = (commit (y, x) r).swap := by
  cases r <;> rfl

theorem trade_valid (x y f : Nat) (side : Bool) (q : Request) (hx : 0 < x) (hy : 0 < y) :
    SoundChange x y (commit (x, y) (tradeSpec x y f side q)) := by
  cases side with
  | false => exact execute_valid x y f q hx hy
  | true =>
    simp only [tradeSpec, ↓reduceIte, commit_reverse]
    obtain ⟨ha, hb, hk⟩ := execute_valid y x f q hy hx
    refine ⟨hb, ha, ?_⟩
    rw [Nat.mul_comm x y]
    exact le_trans hk (le_of_eq (Nat.mul_comm _ _))

def retained (s : Accounts) : Ledger.Receipt → Accounts
  | .Filled a b _ _ _ => (a, b)
  | _ => s

theorem retained_view (s : Accounts) (r : Ledger.Receipt) :
    view (retained s r) = commit (view s) (readReceipt r) := by
  cases r <;> rfl

/-- A generated execution for either direction and either order type.
    The fee is explicit and may change between requests. -/
def TradeStep (s t : Accounts) : Prop :=
  ∃ f side q r, Ledger.trade s.1 s.2 f side q = ok r ∧ t = retained s r

theorem trade_step_valid {s t : Accounts} (h : TradeStep s t) (hs : Live s) :
    Live t ∧ invariantK s ≤ invariantK t := by
  obtain ⟨f, side, q, r, er, et⟩ := h
  obtain ⟨z, ez, spec⟩ := trade_refines s.1 s.2 f side q hs.1 hs.2.1
  have same := Result.ok_injective (ez.symm.trans er)
  subst z
  have ev : view t = commit (view s) (tradeSpec s.1.val s.2.val f.val (reversed side) (readOrder q)) := by
    rw [et, retained_view, spec]
  have good : SoundChange s.1.val s.2.val (view t) := by
    rw [ev]
    exact trade_valid _ _ _ _ _ hs.1 hs.2.1
  have ht : t.1.val < 2^64 := t.1.hBounds
  have hu : t.2.val < 2^64 := t.2.hBounds
  exact ⟨⟨good.1, good.2.1, by unfold limit; omega, by unfold limit; omega⟩, good.2.2⟩

/-- Mixed sequences preserve positive reserves and a nondecreasing product.
    An order rejection contributes an identity transition. -/
theorem trade_history {s t : Accounts} (path : Relation.ReflTransGen TradeStep s t)
    (hs : Live s) : Live t ∧ invariantK s ≤ invariantK t := by
  induction path with
  | refl => exact ⟨hs, le_rfl⟩
  | tail _ step ih =>
    obtain ⟨live, hk⟩ := trade_step_valid step ih.1
    exact ⟨live, le_trans ih.2 hk⟩

end LeanDeFi
