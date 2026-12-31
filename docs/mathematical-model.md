# Mathematical model

## Registers and rejection

A register denotes a natural number of indivisible units between zero and $M=2^{64}-1$. Define $\operatorname{fit}(v)$ as a successful result exactly when $0\le v\le M$. Conversion to a wider type preserves its integer value. Narrowing outside the range returns an error.

| Kernel operation | Mathematical result | Reject when |
|---|---|---|
| credit | $a+b$ | $a+b>M$ |
| debit | $a-b$ | $b>a$ |
| product | $ab$ | $ab>M$ |
| quotient | $\lfloor a/b\rfloor$ | $b=0$ |
| transfer | $(s-n,d+n)$ | $n>s$ or $d+n>M$ |
| issue | $(A+u,S+v)$ | either sum exceeds $M$ |

In a transfer, the invariant is $s+d=I$. The proof treats $I$ as a natural number, even when the sum of two stored balances cannot fit a register. A rejection is committed as the unchanged pair. Zero transfers succeed. The finite-history induction uses the generated transfer at every step.

## Rounding and scale

Write $p=ab=qd+r$ with $0\le r<d$. For positive $d$ the two discrete contracts are

$$qd\le p<(q+1)d,\qquad p\le cd<p+d.$$

They imply $q\le p/d<q+1$ and $c-1<p/d\le c$ in rational arithmetic. The ceiling adds one only when $r$ is nonzero. This avoids computing $p+d-1$. Maximum error for fixed $d$ is $(d-1)/d$ units. Exact divisibility gives the same result in both directions.

The executable multiply-divide computes the full u128 product first. Since $(2^{64}-1)^2<2^{128}$, the product fits even when its u64 projection would fail. A zero denominator rejects. After rounding, values greater than $M$ reject. The [implementation proof](../verification/LeanDeFi/Refinement/Wide.lean) handles the zero divisor and overflow outcomes explicitly. A boundary case is $(M-1)^2=M(M-2)+1$. With divisor $M-2$ the floor is exactly $M$ while the ceiling must return overflow. Checking only the unrounded quotient would miss this case.

Fixed-point multiplication divides by $10^9$ and division multiplies the numerator by $10^9$. Rescaling from $i$ to $j$ places multiplies by $10^{j-i}$ or divides by $10^{i-j}$. Both exponents are restricted to 0 through 19. Downscaling followed by upscaling can lose units. Rates are restricted to 0 through 100 percent or 0 through 10,000 basis points. A rate of 30 bps means 0.30 percent.

## Swap equations

Orient the pool with input reserve $x$ first and output reserve $y$ second. Both are positive. In the no-fee rational model,

$$x'=x+g,\quad y'=\frac{xy}{x+g},\quad x'y'=xy.$$

The executable policy has two roundings. For fee $0\le f<10000$, set

$$e=\left\lfloor\frac{g(10000-f)}{10000}\right\rfloor,\quad
o=\left\lfloor\frac{ye}{x+e}\right\rfloor,\quad
(x',y')=(x+g,y-o).$$

The pool keeps $g-e=\lceil gf/10000\rceil$. Only the output relative to the integer effective input has the sub-unit bound. Against an unrounded fee model there is a second error. For $t=g(10000-f)/10000$ the exact difference between the continuous quotes at $t$ and $e$ is $xy(t-e)/((x+t)(x+e))$. This term can exceed one when the assets have very different unit prices.

From $o(x+e)\le ye$ we obtain $(x+e)(y-o)\ge xy$. Since $e\le g$ and $o<y$, replacing effective input by gross input preserves the inequality. The [exact-input contract](../verification/LeanDeFi/AMM/Input.lean) requires only positive oriented reserves. It rejects an invalid fee, then $x+g>M$, then zero output, then output below the caller's minimum, in that order. Equality with the minimum succeeds for positive output. Because $x+e\le x+g$ and $o<y\le M$, both the denominator and rounded output fit. The numerator $ye$ can use the full 128-bit product.

For exact output $0<w<y$, first require $e_*=\lceil xw/(y-w)\rceil$ and then $g_*=\lceil10000e_* /(10000-f)\rceil$. A forward quote checks attainability. The pool retains discrete surplus. The [inverse pricing model](../verification/LeanDeFi/AMM/Inverse.lean) relates the threshold to the forward quote. For a valid target and fee, a proposed gross input $n$ attains the target exactly when $g_*\le n$. To see this, rewrite $\lceil a/d\rceil\le b$ as $a\le bd$ twice, then use $w(x+e)\le ye$. The [price contract](../verification/LeanDeFi/AMM/Cost.lean) connects the threshold and spending limit to Rust. Since $g_*\ge e_*$, an overflowing first division already rules out any representable price. A representable cost can still exceed the remaining reserve capacity. Side selection, that final check in the wrapper and retention of any discrete surplus are tested on the public interface.

## Shares and vaults

For current supply $S$ and reserve $A$, minting $m$ shares requires $\lceil Am/S\rceil$ units. Burning $b$ releases $\lfloor Ab/S\rfloor$. Cross multiplication shows that the remaining reserve per share cannot fall under either rounding policy. An AMM applies the rule separately to X and Y. The LP supply starts at $x$ and one share stays locked. The product may decrease on withdrawal, which is why liquidity events are excluded from the swap history theorem.

For a vault, $A$ and $S$ must either both be zero or both be positive. Empty conversion uses equal units. Deposit rounds issued shares down, mint rounds required assets up, withdrawal rounds charged shares up, redemption rounds returned assets down. Zero legs and residual one-sided states reject. With 10 assets and 3 shares, depositing 4 issues 1 share. Redeeming that share from the resulting 14/4 state returns 3 assets. No external change is assumed. A caller must authenticate the owner of burned shares.
