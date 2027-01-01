"""Validate public liquidity semantics on full-width and post-swap states."""
from collections import Counter
from fractions import Fraction
from itertools import product
from math import ceil
import subprocess

from quotes import MAX, reference


def snapshots():
    for x, y in product([2, 3, 100, 2**32, MAX - 1, MAX],
                        [1, 2, 7, 100, 2**32, MAX - 1, MAX]):
        yield (x, y, 37, 0), (x, y, x)
    for side, fee in product([1, 2], [0, 1, 30, 999]):
        for x, y in [(100, 100), (200, 700), (1_000, 800), (2**32, 2**33)]:
            row = reference("in", "XY"[side - 1], x, y, fee, 100, 1)
            a, b, s, *_ = map(int, row.split(","))
            yield (x, y, fee, side), (a, b, s)


def expected(state, op, fee, n, mx, my):
    x, y, s = state
    if n == 0:
        return "Dust"
    if op == "burn" and n >= s:
        return "Insufficient"
    if op == "mint" and s + n > MAX:
        return "Capacity"
    # Signed movement toward the pool, rounded toward positive infinity.
    delta = n if op == "mint" else -n
    dx = ceil(Fraction(x * delta, s))
    dy = ceil(Fraction(y * delta, s))
    if max(dx, dy) > MAX:
        return "Capacity"
    if dx > mx or dy > my:
        return "Slippage"
    if not dx or not dy:
        return "Dust"
    if max(x + dx, y + dy) > MAX:
        return "Capacity"
    return f"{x+dx},{y+dy},{s+delta},{fee},{abs(dx)},{abs(dy)}"


def cases():
    for init, state in snapshots():
        x, y, s = state
        for n in sorted({0, 1, 2, 3, s // 2, s - 1, s, MAX - s, MAX - 1, MAX}):
            yield ("burn", *init, n, 0, 0), expected(state, "burn", init[2], n, 0, 0)
            a = min(MAX, ceil(Fraction(x * n, s)))
            b = min(MAX, ceil(Fraction(y * n, s)))
            limits = {(MAX, MAX), (0, 0), (a, b), (max(0, a - 1), b), (a, max(0, b - 1))}
            for mx, my in sorted(limits):
                yield ("mint", *init, n, mx, my), expected(state, "mint", init[2], n, mx, my)


def main():
    rows = list(cases())
    payload = "".join(" ".join(map(str, case)) + "\n" for case, _ in rows)
    run = subprocess.run(["cargo", "run", "--locked", "-q", "-p", "leandefi-amm",
                          "--example", "limits"], text=True, input=payload,
                         stdout=subprocess.PIPE, check=True)
    counts = Counter()
    for (case, want), got in zip(rows, run.stdout.splitlines(), strict=True):
        if got != want:
            raise SystemExit(f"case={case} expected={want} actual={got}")
        counts[(case[0], "success" if "," in got else got)] += 1
    print(f"Limits matched={len(rows)} {dict(counts)}")


if __name__ == "__main__":
    main()
