"""Replay the mixed-history example independently, including both asset flows."""
import csv
from fractions import Fraction
from math import ceil
import subprocess

from quotes import reference

SEED = 0x5A17_F00D_4626_0001
MASK = 2**64 - 1
STEPS = 4096


def expected():
    x, y, shares, fee = 100_003, 200_003, 100_003, 37
    z = SEED
    for i in range(STEPS):
        z ^= (z << 13) & MASK
        z ^= z >> 7
        z ^= (z << 17) & MASK
        n, side = 11 + z % 89, "XY"[z & 1]
        before = Fraction(x * y, shares**2)
        if i % 4 == 0:
            x += ceil(Fraction(x * n, shares))
            y += ceil(Fraction(y * n, shares))
            shares += n
        elif i % 4 == 2:
            x -= x * n // shares
            y -= y * n // shares
            shares -= n
        else:
            op, limit = ("in", 1) if i % 4 == 1 else ("out", 500)
            row = reference(op, side, x, y, fee, n, limit)
            # Only the reserve pair comes from the single-order price oracle.
            # Shares carry forward from the preceding history state.
            x, y, *_ = map(int, row.split(","))
        if Fraction(x * y, shares**2) < before:
            raise SystemExit(f"Reference dilution at step {i}")
        yield i, x, y, shares, fee


def main():
    run = subprocess.run(["cargo", "run", "-q", "--locked", "-p", "leandefi-amm",
                          "--example", "history"], text=True, stdout=subprocess.PIPE, check=True)
    rows = csv.reader(run.stdout.splitlines())
    if next(rows) != ["step", "x", "y", "supply", "fee"]:
        raise SystemExit("Unexpected history header")
    for want, row in zip(expected(), rows, strict=True):
        actual = tuple(map(int, row))
        if actual != want:
            raise SystemExit(f"seed={SEED:#x} expected={want} actual={actual}")
    print(f"History seed={SEED:#x} matched={STEPS} final={actual[1:]}")


if __name__ == "__main__":
    main()
