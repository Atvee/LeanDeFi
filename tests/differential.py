"""Black-box comparison with exact Python integers and fractions. No RPC or network."""
from collections import Counter
from fractions import Fraction
from itertools import product
from math import ceil, floor
import random
import subprocess

MAX = 2**64 - 1
SCALE = 10**9
SEED = 4626001
EDGE = [0, 1, 2, 3, 10, 100, 10_000, SCALE, 2**32, 2**63, MAX - 1, MAX]


def reference(op, x, y, d, up):
    if op == "unsigned":
        return "Negative" if x < 0 else "Overflow" if x > MAX else str(x)
    if op == "move":
        return f"{x-d},{y+d}" if d <= x and y + d <= MAX else "Rejected"
    if op == "scale" and max(y, d) > 19:
        return "InvalidScale"
    if (op == "bps" and y > 10_000) or (op == "pct" and y > 100):
        return "InvalidRate"
    try:
        exact = {
            "add": lambda: x + y,
            "sub": lambda: x - y,
            "mul": lambda: x * y,
            "div": lambda: x // y,
            "narrow": lambda: (x << 64) + y,
            "ceil": lambda: Fraction(x, y),
            "md": lambda: Fraction(x * y, d),
            "fm": lambda: Fraction(x * y, SCALE),
            "fd": lambda: Fraction(x * SCALE, y),
            "bps": lambda: Fraction(x * y, 10_000),
            "pct": lambda: Fraction(x * y, 100),
            "scale": lambda: Fraction(x * 10**d, 10**y),
        }[op]()
    except ZeroDivisionError:
        return "ZeroDivisor"
    z = (ceil if up else floor)(exact)
    return "Underflow" if z < 0 else "Overflow" if z > MAX else str(z)


def cases():
    rng = random.Random(SEED)
    for x in [-(2**127), -MAX, -1, 0, 1, MAX - 1, MAX, MAX + 1, 2**127 - 1]:
        yield "unsigned", x, 0, 0, 0
    for x, src, dst, up in product(EDGE, [*range(21), 255], [*range(21), 255], (0, 1)):
        yield "scale", x, src, dst, up
    for x, y in product(EDGE, repeat=2):
        for op in ("add", "sub", "mul", "div"):
            yield op, x, y, 0, 0
        for d in EDGE:
            yield "move", x, y, d, 0
            for up in (0, 1):
                yield "md", x, y, d, up
        yield "narrow", x, y, 0, 0
        yield "ceil", x, y, 0, 1
    # The floor is MAX with nonzero remainder. Only the ceiling overflows.
    for up in (0, 1):
        yield "md", MAX - 1, MAX - 1, MAX - 2, up
    for _ in range(1500):
        x, y, d = (rng.getrandbits(64) for _ in range(3))
        yield "move", x, y, d, 0
        for up in (0, 1):
            for op in ("md", "fm", "fd"):
                yield op, x, y, d, up
            yield "scale", x, rng.randrange(21), rng.randrange(21), up
            yield "bps", x, rng.randrange(10_002), d, up
            yield "pct", x, rng.randrange(102), d, up


def main():
    rows = list(cases())
    stdin = "".join(" ".join(map(str, case)) + "\n" for case in rows)
    run = subprocess.run(["cargo", "run", "--locked", "-q", "-p", "leandefi-math",
                          "--example", "oracle"], text=True, input=stdin,
                         stdout=subprocess.PIPE, check=True)
    for i, (case, actual) in enumerate(zip(rows, run.stdout.splitlines(), strict=True)):
        expected = reference(*case)
        if expected != actual:
            raise SystemExit(f"seed={SEED} row={i} {case} expected={expected} actual={actual}")
    print(f"seed={SEED} matched={len(rows)} {dict(Counter(x[0] for x in rows))}")


if __name__ == "__main__":
    main()
