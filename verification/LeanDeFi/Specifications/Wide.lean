import LeanDeFi.Specifications.Ledger
import LeanDeFi.Arithmetic.Rounding

namespace LeanDeFi

/-- Mathematical outcomes distinguish an invalid request from an unrepresentable answer. -/
inductive Outcome where
  | value (n : Nat)
  | overflow
  | zeroDivisor
  | invalidRate
  | invalidScale
  | negative
  deriving DecidableEq

def bounded (n : Nat) : Outcome :=
  if n ≤ limit then .value n else .overflow

/-- Multiply in unbounded naturals, round once, then test representability. -/
def mulDivSpec (a b d : Nat) (up : Bool) : Outcome :=
  if d = 0 then .zeroDivisor
  else bounded (if up then roundUp (a * b) d else a * b / d)

def rateSpec (n r base : Nat) (up : Bool) : Outcome :=
  if base < r then .invalidRate else mulDivSpec n r base up

def unsignedSpec (x : Int) : Outcome :=
  if x < 0 then .negative else bounded x.toNat

/-- Convert the unit in a single rational operation. Only the final value rounds. -/
def rescaleSpec (v src dst : Nat) (up : Bool) : Outcome :=
  if 19 < src then .invalidScale
  else if 19 < dst then .invalidScale
  else mulDivSpec v (10 ^ dst) (10 ^ src) up

end LeanDeFi
