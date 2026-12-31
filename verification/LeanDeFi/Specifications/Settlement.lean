import LeanDeFi.Specifications.Swap
import LeanDeFi.Specifications.Cost

namespace LeanDeFi

/-- Amount and limit are always in different assets. -/
inductive Request where
  | input (gross minimum : Nat)
  | output (want maximum : Nat)

inductive Receipt where
  | invalid
  | capacity
  | slippage
  | dust
  | filled (x y gross output paid : Nat)
  deriving DecidableEq

def addGross (g : Nat) : Answer → Receipt
  | .invalid => .invalid
  | .capacity => .capacity
  | .slippage => .slippage
  | .dust => .dust
  | .filled a b o p => .filled a b g o p

/-- A price can be affordable while leaving no space to store the input.
    The pool releases exactly the requested amount, including at a price jump. -/
def outputSpec (x y w f m : Nat) : Receipt :=
  match costSpec x y w f m with
  | .invalid => .invalid
  | .capacity => .capacity
  | .slippage => .slippage
  | .gross g =>
    if x + g ≤ limit then .filled (x + g) (y - w) g w (g - netInput g f)
    else .capacity

def executeSpec (x y f : Nat) : Request → Receipt
  | .input g m => addGross g (inputSpec x y g f m)
  | .output w m => outputSpec x y w f m

/-- Return balances in the original order. The quantities stay in trade order. -/
def reverseReceipt : Receipt → Receipt
  | .filled a b g o p => .filled b a g o p
  | other => other

def tradeSpec (x y f : Nat) (reverse : Bool) (q : Request) : Receipt :=
  if reverse then reverseReceipt (executeSpec y x f q)
  else executeSpec x y f q

def commit (p : Nat × Nat) : Receipt → Nat × Nat
  | .filled a b _ _ _ => (a, b)
  | _ => p

/-- Recover all domain conditions and the least cost from a successful price. -/
theorem cost_fields {x y w f m g : Nat} (h : costSpec x y w f m = .gross g) :
    0 < w ∧ w < y ∧ f < 10000 ∧ g ≤ m ∧ g = requiredGross x y f w := by
  unfold costSpec at h
  split at h <;> try contradiction
  split at h <;> try contradiction
  split at h <;> try contradiction
  unfold checkSpend at h
  split at h <;> try contradiction
  split at h <;> try contradiction
  cases h
  exact ⟨by omega, by omega, by omega, by omega, rfl⟩

/-- The actual release may be strictly less than the price's forward quote. -/
theorem output_filled {x y w f m a b g o p : Nat} (hx : 0 < x)
    (h : outputSpec x y w f m = .filled a b g o p) :
    g ≤ m ∧ o = w ∧ 0 < o ∧ f < 10000 ∧ x + g ≤ limit ∧
    a = x + g ∧ b = y - o ∧ p = g - netInput g f ∧
    ∀ n, g ≤ n ↔ o ≤ quote x y (netInput n f) := by
  unfold outputSpec at h
  cases hc : costSpec x y w f m with
  | invalid | capacity | slippage => rw [hc] at h; contradiction
  | gross z =>
    obtain ⟨hw, hy, hf, hm, eq⟩ := cost_fields hc
    simp only [hc] at h
    split at h <;> try contradiction
    cases h
    refine ⟨hm, rfl, hw, hf, by assumption, rfl, rfl, rfl, ?_⟩
    intro n
    rw [eq]
    exact inverse_quote_iff x y n f w hx hf hy

/-- Both ways of computing the retained fee coincide at every valid rate. -/
theorem fee_identity (g f : Nat) (hf : f ≤ 10000) :
    roundUp (g * f) 10000 = g - netInput g f := by
  obtain ⟨a, b⟩ := fee_rounding g f hf
  obtain ⟨c, d⟩ := ceil_bounds (g * f) 10000 (by decide)
  omega

end LeanDeFi
