import LeanDeFi.AMM.Liquidity

open Aeneas Aeneas.Std Result

namespace LeanDeFi

def point (p : Ledger.Pool) : LPPoint := ⟨(p.x, p.y), p.shares.val⟩

def PoolValid (p : Ledger.Pool) : Prop :=
  Backed (point p) ∧ p.fee.val < 10000

/-- One locked share leaves at least one share for the initializer. -/
theorem new_refines (x y f : U64) :
    if x.val ≤ 1 ∨ y.val = 0 ∨ 10000 ≤ f.val then
      Ledger.pool.Pool.new x y f = ok (.Err .Invalid)
    else Ledger.pool.Pool.new x y f = ok (.Ok ⟨x, y, x, f⟩) ∧ PoolValid ⟨x, y, x, f⟩ := by
  unfold Ledger.pool.Pool.new Ledger.LOCKED
  have hz : y = 0#u64 ↔ y.val = 0 := UScalar.eq_equiv y (0#u64)
  by_cases hx : x.val ≤ 1
  · rw [ite_eq_left (Or.inl hx), ite_eq_left (show x ≤ 1#u64 from hx)]
  rw [ite_eq_right (show ¬ x ≤ 1#u64 from hx)]
  by_cases hy : y.val = 0
  · rw [ite_eq_left (Or.inr (Or.inl hy)), ite_eq_left (hz.mpr hy)]
  rw [ite_eq_right (mt hz.mp hy)]
  by_cases hf : 10000 ≤ f.val
  · rw [ite_eq_left (Or.inr (Or.inr hf)), ite_eq_left (show f ≥ 10000#u64 from hf)]
  rw [ite_eq_right (show ¬ (x.val ≤ 1 ∨ y.val = 0 ∨ 10000 ≤ f.val) by omega),
    ite_eq_right (show ¬ f ≥ 10000#u64 from hf)]
  have bx : x.val < 2^64 := x.hBounds
  have by' : y.val < 2^64 := y.hBounds
  refine ⟨rfl, ?_⟩
  simp only [PoolValid, Backed, point, Live, limit]
  omega

theorem state_refines (p : Ledger.Pool) :
    Ledger.pool.Pool.state p = ok (p.x, p.y, p.shares, p.fee) := by rfl

abbrev FillResult := core.result.Result Ledger.Fill Ledger.PoolError

/-- Preserve the fee setting and supply. The fee paid belongs to the receipt. -/
def Reports (p : Ledger.Pool) (run : Result FillResult) : Receipt → Prop
  | .invalid => run = ok (.Err .Invalid)
  | .dust => run = ok (.Err .Dust)
  | .capacity => run = ok (.Err .Capacity)
  | .slippage => run = ok (.Err .Slippage)
  | .filled a b g o paid => ∃ r : Ledger.Fill,
      run = ok (.Ok r) ∧ r.pool.x.val = a ∧ r.pool.y.val = b ∧
      r.pool.shares = p.shares ∧ r.pool.fee = p.fee ∧
      r.input.val = g ∧ r.output.val = o ∧ r.fee.val = paid

theorem settle_refines (p : Ledger.Pool) (side : Ledger.Side) (q : Ledger.Order)
    (hp : PoolValid p) :
    Reports p (Ledger.pool.Pool.settle p side q)
      (tradeSpec p.x.val p.y.val p.fee.val (reversed side) (readOrder q)) := by
  obtain ⟨r, hr, er⟩ := trade_refines p.x p.y p.fee side q hp.1.1.1 hp.1.1.2.1
  rw [← er]
  simp only [Ledger.pool.Pool.settle, hr, Aeneas.Std.bind_ok]
  cases r with
  | Invalid | Dust | Capacity | Slippage => rfl
  | Filled a b g o fee => exact ⟨_, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

theorem swap_refines (p : Ledger.Pool) (side : Ledger.Side) (g minOut : U64)
    (hp : PoolValid p) :
    Reports p (Ledger.pool.Pool.swap p side g minOut)
      (tradeSpec p.x.val p.y.val p.fee.val (reversed side) (.input g.val minOut.val)) :=
  settle_refines p side (.Input g minOut) hp

theorem quote_refines (p : Ledger.Pool) (side : Ledger.Side) (g : U64)
    (hp : PoolValid p) :
    Reports p (Ledger.pool.Pool.quote p side g)
      (tradeSpec p.x.val p.y.val p.fee.val (reversed side) (.input g.val 0)) :=
  swap_refines p side g (0#u64) hp

theorem exact_out_refines (p : Ledger.Pool) (side : Ledger.Side) (want maxIn : U64)
    (hp : PoolValid p) :
    Reports p (Ledger.pool.Pool.exact_out p side want maxIn)
      (tradeSpec p.x.val p.y.val p.fee.val (reversed side) (.output want.val maxIn.val)) :=
  settle_refines p side (.Output want maxIn) hp

end LeanDeFi
