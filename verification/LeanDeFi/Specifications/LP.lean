import LeanDeFi.Specifications.Wide

namespace LeanDeFi

/-- New reserves, supply and both external transfers, or a precise refusal. -/
inductive Liquidity where
  | dust
  | capacity
  | insufficient
  | slippage
  | moved (x y supply dx dy : Nat)

/-- Storage checks for the two reserves follow both spending limits. -/
def fundSpec (x y t dx dy mx my : Nat) : Liquidity :=
  if mx < dx then .slippage
  else if my < dy then .slippage
  else if x + dx ≤ limit ∧ y + dy ≤ limit then .moved (x + dx) (y + dy) t dx dy
  else .capacity

def depositSpec (x y s m mx my : Nat) : Liquidity :=
  if m = 0 then .dust
  else if s + m ≤ limit then
    let dx := roundUp (x * m) s
    let dy := roundUp (y * m) s
    if dx ≤ limit then
      if dy ≤ limit then fundSpec x y (s + m) dx dy mx my else .capacity
    else .capacity
  else .capacity

/-- The last share is permanently locked. Reject a payout with a zero leg. -/
def withdrawSpec (x y s b : Nat) : Liquidity :=
  if b = 0 then .dust
  else if s ≤ b then .insufficient
  else
    let dx := x * b / s
    let dy := y * b / s
    if dx = 0 then .dust
    else if dy = 0 then .dust
    else .moved (x - dx) (y - dy) (s - b) dx dy

end LeanDeFi
