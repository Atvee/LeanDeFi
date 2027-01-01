"""Public vault API versus exact rates and signed changes of aggregate balances."""
from collections import Counter
from fractions import Fraction
from itertools import product
from math import ceil, floor
import subprocess

MAX = 2**64 - 1


def expected(op, a, s, n):
    if bool(a) != bool(s):
        return "InvalidTotals"
    if (op == "withdraw" and n > a) or (op == "redeem" and n > s):
        return "Insufficient"
    incoming = op in ("deposit", "mint")
    sign = 1 if incoming else -1
    # Round the signed change of assets up, the signed change of shares down.
    rate = Fraction(a, s) if s else Fraction(1)
    if op in ("deposit", "withdraw"):
        da, ds = sign * n, floor(sign * n / rate)
    else:
        da, ds = ceil(sign * n * rate), sign * n
    if da == 0 or ds == 0:
        return "Dust"
    if max(a + da, s + ds) > MAX:
        return "Overflow"
    if bool(a + da) != bool(s + ds):
        return "InvalidTotals"
    return f"{a+da},{s+ds},{abs(da)},{abs(ds)}"


def main():
    grid = [0, 1, 2, 3, 7, 10, 2**32, MAX - 1, MAX]
    rows = []
    for op, a, s in product(["deposit", "mint", "withdraw", "redeem"], grid, grid):
        for n in sorted(set(grid + [max(a - 1, 0), max(s - 1, 0), MAX - a, MAX - s])):
            rows.append((f"{op} {a} {s} {n}", expected(op, a, s, n)))
    payload = "".join(case + "\n" for case, _ in rows)
    run = subprocess.run(["cargo", "run", "--locked", "-q", "-p", "leandefi-vault",
                          "--example", "flows"], input=payload, text=True,
                         stdout=subprocess.PIPE, check=True)
    counts = Counter()
    for (case, want), got in zip(rows, run.stdout.splitlines(), strict=True):
        if got != want:
            raise SystemExit(f"case={case} expected={want} actual={got}")
        counts["success" if "," in got else got] += 1
    print(f"Vault matched={len(rows)} {dict(counts)}")


if __name__ == "__main__":
    main()
