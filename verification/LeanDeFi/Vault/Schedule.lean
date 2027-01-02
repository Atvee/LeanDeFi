import LeanDeFi.Vault.ExitHistory

open Aeneas Aeneas.Std Result

namespace LeanDeFi

/-- Treat a missing slot as holding zero for the balance equation only.
    The Rust call still distinguishes UnknownOwner from Dust. -/
def unitsAt {N : Usize} (b : VBook N) (j : Nat) : Nat :=
  (claims b.balances)[j]?.getD 0

def paidBy {N : Usize} : Flow (VBook N) → Nat
  | .Err _ => 0
  | .Ok (_, u, _) => u.val

def burnedBy {N : Usize} : Flow (VBook N) → Nat
  | .Err _ => 0
  | .Ok (_, _, v) => v.val

/-- The caller executes the given list left to right, installing each returned
    snapshot on success. Both counters are mathematical observations. -/
def runExits {N : Usize} (order : List Usize) (b : VBook N) (paid burned : Nat) :
    Result (VBook N × Nat × Nat) :=
  match order with
  | [] => ok (b, paid, burned)
  | i :: tail => do
    let r ← Ledger.positions.redeem_all b i
    runExits tail (flowAfter b r) (paid + paidBy r) (burned + burnedBy r)

/-- In a reachable state, the selected claim is zero after the request.
    The other claims are unchanged. This includes both kinds of refusal. -/
theorem exit_slot_effect {N : Usize} {start b : VBook N}
    (init : Ledger.positions.open_vault N = ok start)
    (path : Relation.ReflTransGen OwnedVaultStep start b) (i : Usize) :
    ∃ r, Ledger.positions.redeem_all b i = ok r ∧
      ∀ j, unitsAt (flowAfter b r) j = if j = i.val then 0 else unitsAt b j := by
  have ref := redeem_all_refines b i
  split at ref
  next bad =>
    have outside : (claims b.balances).length ≤ i.val := by simpa [claims] using bad
    refine ⟨_, ref, ?_⟩
    intro j
    by_cases eq : j = i.val
    · subst j
      simp [flowAfter, unitsAt, List.getElem?_eq_none outside]
    · simp [flowAfter, eq]
  obtain ⟨h, hit, _⟩ := ref
  by_cases zero : h.val = 0
  · have refusal := redeem_all_exact (reachable_backing init path).1 hit
    simp only [PaysOut, zero, entitlement, Nat.zero_mul, Nat.zero_div, ↓reduceIte] at refusal
    refine ⟨_, refusal, ?_⟩
    intro j
    by_cases eq : j = i.val
    · subst j
      simp [flowAfter, unitsAt, hit, zero]
    · simp [flowAfter, eq]
  obtain ⟨out, u, v, call, _, _, _, _, slots⟩ := reachable_exit init path hit (by omega)
  have inside : i.val < (claims b.balances).length := by
    by_contra bad
    rw [List.getElem?_eq_none (Nat.le_of_not_lt bad)] at hit
    contradiction
  refine ⟨_, call, ?_⟩
  intro j
  by_cases eq : j = i.val
  · subst j
    simp [flowAfter, unitsAt, slots, inside]
  · simp [flowAfter, unitsAt, slots, eq, Ne.symm eq]

theorem extend_exit_trace {N : Usize} {b q : VBook N} {p d : Nat} {i : Usize}
    {r : Flow (VBook N)} (trace : ExitTrace b q p d)
    (hr : Ledger.positions.redeem_all q i = ok r) :
    ExitTrace b (flowAfter q r) (p + paidBy r) (d + burnedBy r) := by
  cases r with
  | Err _ => exact .refuse trace hr
  | Ok data =>
    obtain ⟨out, u, v⟩ := data
    exact .pay trace hr

/-- Every finite order completes in the extracted semantics. Prefix receipts
    accumulate and the final balance depends only on membership in the order. -/
theorem exit_schedule {N : Usize} {start b q : VBook N} {p d : Nat}
    (init : Ledger.positions.open_vault N = ok start)
    (path : Relation.ReflTransGen OwnedVaultStep start q)
    (trace : ExitTrace b q p d) (order : List Usize) :
    ∃ out paid burned, runExits order q p d = ok (out, paid, burned) ∧
      ExitTrace b out paid burned ∧
      ∀ j, unitsAt out j =
        if j ∈ order.map (fun i => i.val) then 0 else unitsAt q j := by
  induction order generalizing q p d with
  | nil => exact ⟨q, p, d, rfl, trace, by simp⟩
  | cons i tail ih =>
    obtain ⟨r, call, effect⟩ := exit_slot_effect init path i
    obtain ⟨out, paid, burned, run, history, slots⟩ :=
      ih (path.trans (redemption_step call)) (extend_exit_trace trace call)
    refine ⟨out, paid, burned, ?_, history, ?_⟩
    · simpa only [runExits, call, Aeneas.Std.bind_ok] using run
    · intro j
      rw [slots, effect]
      by_cases eq : j = i.val
      · simp [eq]
      · simp [eq]

theorem sum_zero_iff_slots (xs : List Nat) :
    xs.sum = 0 ↔ ∀ j : Nat, xs[j]?.getD 0 = 0 := by
  induction xs with
  | nil => simp
  | cons x xs ih =>
    rw [List.sum_cons]
    constructor
    · intro h j
      cases j with
      | zero => simpa using (show x = 0 by omega)
      | succ j => simpa using ih.mp (by omega) j
    · intro h
      have first : x = 0 := by simpa using h 0
      have rest : xs.sum = 0 := ih.mpr (fun j => by simpa using h (j + 1))
      omega

/-- Only initially funded indices need to appear. No sorting, uniqueness,
    index validity or positive supply hypothesis is required. -/
def CoversFunded {N : Usize} (b : VBook N) (order : List Usize) : Prop :=
  ∀ j : Nat, 0 < unitsAt b j → j ∈ order.map (fun i => i.val)

/-- A necessary and sufficient condition for a scheduled run to pay all
    assets and burn all shares. The execution witness is constructed here. -/
theorem scheduled_exit_iff {N : Usize} {start b : VBook N}
    (init : Ledger.positions.open_vault N = ok start)
    (path : Relation.ReflTransGen OwnedVaultStep start b) (order : List Usize) :
    ∃ out paid burned, runExits order b 0 0 = ok (out, paid, burned) ∧
      ExitTrace b out paid burned ∧
      (out.state.shares.val = 0 ↔ CoversFunded b order) ∧
      (paid = b.state.assets.val ∧ burned = b.state.shares.val ↔ CoversFunded b order) := by
  obtain ⟨out, paid, burned, run, history, slots⟩ :=
    exit_schedule init path (.start b) order
  obtain ⟨valid, a, s⟩ := exit_trace_conserves (reachable_backing init path).1 history
  have total : (claims out.balances).sum = out.state.shares.val := valid.2
  have clear : out.state.shares.val = 0 ↔ CoversFunded b order := by
    rw [← total, sum_zero_iff_slots]
    change (∀ j, unitsAt out j = 0) ↔ _
    constructor
    · intro zero j positive
      have eq := zero j
      rw [slots] at eq
      by_contra missing
      rw [ite_eq_right missing] at eq
      omega
    · intro cover j
      rw [slots]
      split
      · rfl
      next missing =>
        by_contra positive
        exact missing (cover j (by omega))
  refine ⟨out, paid, burned, run, history, clear, ?_⟩
  rw [← clear]
  constructor
  · intro h
    omega
  · intro empty
    have az := valid.1.mpr empty
    omega

end LeanDeFi
