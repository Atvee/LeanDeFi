import LeanDeFi.AMM.Pool
import LeanDeFi.AMM.LPRefinement

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- Recover the exact success constructor and fee from a completed call. -/
theorem lp_returned {p q : Ledger.Pool} {dx dy : U64} {run : Result LPResult}
    {spec : Liquidity} (h : ReturnsLP p run spec) (hr : run = ok (.Ok (q, dx, dy))) :
    spec = .moved q.x.val q.y.val q.shares.val dx.val dy.val ∧ q.fee = p.fee := by
  cases spec with
  | dust | insufficient | capacity | slippage =>
    simp only [ReturnsLP, hr] at h
    cases Result.ok_injective h
  | moved x y t a b =>
    obtain ⟨u, v, w, hu, ex, ey, es, ef, ea, eb⟩ := h
    have eq := Result.ok_injective (hu.symm.trans hr)
    cases eq
    exact ⟨by rw [ex, ey, es, ea, eb], ef⟩

/-- Successful deposits are exactly priced model events and respect both maxima. -/
theorem deposit_event {p q : Ledger.Pool} {m mx my dx dy : U64}
    (hp : PoolValid p)
    (hr : Ledger.pool.Pool.deposit p m mx my = ok (.Ok (q, dx, dy))) :
    LPEvent (point p) (point q) ∧ q.fee = p.fee ∧ dx.val ≤ mx.val ∧ dy.val ≤ my.val := by
  obtain ⟨spec, fee⟩ := lp_returned (deposit_refines p m mx my hp.1.2.1) hr
  simp only [depositSpec, fundSpec] at spec
  split_ifs at spec <;> try contradiction
  injection spec with x y s a b
  refine ⟨LPEvent.deposit m.val dx.val dy.val (by omega) s.symm ?_
    a.symm b.symm ?_ ?_, fee, by omega, by omega⟩
  · change q.shares.val ≤ limit
    omega
  · change q.x.val = p.x.val + dx.val
    rw [← a, x]
  · change q.y.val = p.y.val + dy.val
    rw [← b, y]

/-- No subtraction in a successful burn can lose information through truncation. -/
theorem withdraw_event {p q : Ledger.Pool} {b dx dy : U64}
    (hr : Ledger.pool.Pool.withdraw p b = ok (.Ok (q, dx, dy))) :
    LPEvent (point p) (point q) ∧ q.fee = p.fee := by
  obtain ⟨spec, fee⟩ := lp_returned (withdraw_refines p b) hr
  simp only [withdrawSpec] at spec
  split_ifs at spec <;> try contradiction
  injection spec with x y s a c
  have hb : b.val < p.shares.val := by omega
  obtain ⟨_, _, ex, bx⟩ := payout_leg p.x b p.shares hb
  obtain ⟨_, _, ey, by'⟩ := payout_leg p.y b p.shares hb
  refine ⟨LPEvent.withdraw b.val dx.val dy.val (by omega) hb s.symm
    a.symm c.symm ⟨by omega, by omega⟩ ?_ ?_, fee⟩
  · change p.x.val = q.x.val + dx.val
    omega
  · change p.y.val = q.y.val + dy.val
    omega

theorem settle_event {p : Ledger.Pool} {fill : Ledger.Fill} (side : Ledger.Side)
    (order : Ledger.Order) (hp : PoolValid p)
    (hr : Ledger.pool.Pool.settle p side order = ok (.Ok fill)) :
    LPEvent (point p) (point fill.pool) ∧ fill.pool.fee = p.fee := by
  obtain ⟨r, er, _⟩ := trade_refines p.x p.y p.fee side order hp.1.1.1 hp.1.1.2.1
  simp only [Ledger.pool.Pool.settle, er, Aeneas.Std.bind_ok] at hr
  cases r with
  | Invalid | Capacity | Dust | Slippage => cases Result.ok_injective hr
  | Filled a b g o paid =>
    have eq := Result.ok_injective hr
    cases eq
    exact ⟨LPEvent.order ⟨p.fee, side, order, .Filled a b g o paid, er, rfl⟩ rfl, rfl⟩

/-- A caller installs the next pool on success and retains its copy on refusal. -/
def afterLP (p : Ledger.Pool) : LPResult → Ledger.Pool
  | .Ok (q, _, _) => q
  | .Err _ => p

def afterOrder (p : Ledger.Pool) : FillResult → Ledger.Pool
  | .Ok r => r.pool
  | .Err _ => p

/-- These edges require actual generated returns, including for rejected calls.
    A quote is read-only. Installing its result is a swap with minimum zero. -/
inductive PoolStep : Ledger.Pool → Ledger.Pool → Prop
  | deposit {p m mx my r} (h : Ledger.pool.Pool.deposit p m mx my = ok r) :
      PoolStep p (afterLP p r)
  | withdraw {p b r} (h : Ledger.pool.Pool.withdraw p b = ok r) :
      PoolStep p (afterLP p r)
  | swap {p side g minOut r} (h : Ledger.pool.Pool.swap p side g minOut = ok r) :
      PoolStep p (afterOrder p r)
  | exactOut {p side want maxIn r} (h : Ledger.pool.Pool.exact_out p side want maxIn = ok r) :
      PoolStep p (afterOrder p r)

/-- Successful operations refine LP events. Rejected operations stutter. -/
theorem pool_step_event {p q : Ledger.Pool} (step : PoolStep p q) (hp : PoolValid p) :
    p = q ∨ (LPEvent (point p) (point q) ∧ q.fee = p.fee) := by
  cases step with
  | @deposit p m mx my r h =>
    cases r with
    | Err _ => exact .inl rfl
    | Ok data =>
      obtain ⟨q, dx, dy⟩ := data
      obtain ⟨ev, fee, _⟩ := deposit_event hp h
      exact .inr ⟨ev, fee⟩
  | @withdraw p b r h =>
    cases r with
    | Err _ => exact .inl rfl
    | Ok data =>
      obtain ⟨q, dx, dy⟩ := data
      exact .inr (withdraw_event h)
  | @swap p side g minOut r h =>
    cases r with
    | Err _ => exact .inl rfl
    | Ok fill => exact .inr (settle_event side (.Input g minOut) hp h)
  | @exactOut p side want maxIn r h =>
    cases r with
    | Err _ => exact .inl rfl
    | Ok fill => exact .inr (settle_event side (.Output want maxIn) hp h)

/-- For any finite history of public calls, all reserves and supply stay
    positive, the rate is constant, and K per squared share cannot fall. -/
theorem public_pool_history {p q : Ledger.Pool} (path : Relation.ReflTransGen PoolStep p q)
    (hp : PoolValid p) : PoolValid q ∧ q.fee = p.fee ∧ NoDilution (point p) (point q) := by
  induction path with
  | refl => exact ⟨hp, rfl, le_rfl⟩
  | tail _ step ih =>
    rcases pool_step_event step ih.1 with eq | ⟨ev, fee⟩
    · rw [← eq]
      exact ih
    · obtain ⟨live, mono⟩ := lp_event_valid ev ih.1.1
      exact ⟨⟨live, by rw [fee]; exact ih.1.2⟩, fee.trans ih.2.1,
        no_dilution_trans ih.1.1.2.1 ih.2.2 mono⟩

end LeanDeFi
