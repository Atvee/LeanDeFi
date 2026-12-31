"""Compare the public Rust pool against a complement formula and monotone search."""
from collections import Counter
from fractions import Fraction
from math import ceil
import random
import subprocess

MAX = (1 << 64) - 1
SEED = 20261231


def quote(x, y, fee, gross):
    paid = ceil(Fraction(gross * fee, 10_000))
    reserve = ceil(Fraction(x * y, x + gross - paid))
    return y - reserve, paid


def least_input(x, y, fee, want):
    # Search unbounded reserve arithmetic up to the largest representable gross
    # amount. This avoids reusing either of the two divisions in the inverse.
    low, high = 0, MAX
    if quote(x, y, fee, high)[0] < want:
        return None
    while low < high:
        mid = (low + high) // 2
        if quote(x, y, fee, mid)[0] >= want:
            high = mid
        else:
            low = mid + 1
    return low


def reference(op, side, first, second, fee, amount, limit):
    x, y = (first, second) if side == "X" else (second, first)
    if op == "out":
        if not 0 < amount < y:
            return "Invalid"
        gross = least_input(x, y, fee, amount)
        if gross is None:
            return "Capacity"
        if gross > limit:
            return "Slippage"
    else:
        gross = amount
    if x + gross > MAX:
        return "Capacity"
    out, paid = quote(x, y, fee, gross)
    if op == "out":
        out = amount
    elif not out:
        return "Dust"
    elif out < limit:
        return "Slippage"
    a, b = x + gross, y - out
    if side == "Y":
        a, b = b, a
    return f"{a},{b},{first},{fee},{gross},{out},{paid}"


def cases():
    rng = random.Random(SEED)
    for i in range(600):
        first = rng.choice([2, 2**32, MAX, rng.randint(2, MAX)])
        second = rng.choice([1, 10_000, MAX, rng.randint(1, MAX)])
        fee = rng.choice([0, 1, 30, 9_999, rng.randrange(10_000)])
        side = "XY"[i % 2]
        x, y = (first, second) if side == "X" else (second, first)
        gross = rng.choice([0, 1, MAX - x, MAX, rng.randint(0, MAX - x)])
        out, _ = quote(x, y, fee, gross)
        for minimum in (0, out, out + 1):
            yield "in", side, first, second, fee, gross, minimum
        want = rng.choice([0, 1, out, y - 1, y, rng.randint(1, y)])
        for maximum in (MAX, gross, max(0, gross - 1)):
            yield "out", side, first, second, fee, want, maximum


def main():
    rows = list(cases())
    stdin = "".join(" ".join(map(str, row)) + "\n" for row in rows)
    run = subprocess.run(["cargo", "run", "-q", "--locked", "-p", "leandefi-amm",
                          "--example", "quotes"], input=stdin, text=True,
                         stdout=subprocess.PIPE, check=True)
    counts = Counter()
    for row, actual in zip(rows, run.stdout.splitlines(), strict=True):
        expected = reference(*row)
        if actual != expected:
            raise SystemExit(f"seed={SEED} case={row} expected={expected} actual={actual}")
        counts[(row[0], "fill" if "," in actual else actual)] += 1
    print(f"AMM seed={SEED} matched={len(rows)} {dict(counts)}")


if __name__ == "__main__":
    main()
