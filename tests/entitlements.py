"""Compare independent whole-book exit quotes with two actual exit orders."""
from collections import Counter
from fractions import Fraction
import random
import subprocess

SEED = 20270103
MAX = 2**64 - 1
SLOTS = 8
POOL = [10_000, 20_000, 10_000, 37]
LP = [0, 0, 0, 9999, 0, 0, 0, 0]


def portfolios(rng):
    yield [0] * SLOTS, 0
    yield [1, 1, 1, 1, 0, 0, 0, 0], 7
    yield [2, 1, 0, 0, 0, 0, 0, 0], 10
    yield [MAX - 2, 1, 0, 0, 0, 0, 0, 0], MAX
    yield [1, 0, 0, 0, 0, 0, 0, 0], MAX
    yield [0, 0, 0, 0, 0, 0, 0, MAX], MAX
    for _ in range(506):
        total = rng.choice([rng.randrange(1, 32), rng.randrange(1, MAX + 1)])
        cuts = [0] + sorted(rng.randrange(total + 1) for _ in range(SLOTS - 1)) + [total]
        weights = [hi - lo for lo, hi in zip(cuts, cuts[1:])]
        assets = rng.choice([total, MAX, rng.randrange(total, MAX + 1)])
        yield weights, assets


def quote(a, xs, i):
    if i >= SLOTS:
        return "UnknownOwner", 0, 0
    if not xs[i]:
        return "Vault(Dust)", 0, 0
    ideal = Fraction(xs[i] * a, sum(xs))
    return "Ok", int(ideal), xs[i]


def build():
    rows, counts = [], Counter()

    def expect(command, a, xs, status, x, y):
        fields = [status, x, y, 0, *POOL, a, sum(xs), *LP, *xs]
        rows.append((command, ",".join(map(str, fields))))
        counts[command.split()[0] if status == "Ok" else status] += 1

    rng = random.Random(SEED)
    max_gap = 0
    differing = 0
    for initial, assets in portfolios(rng):
        supply = sum(initial)
        active = sum(h > 0 for h in initial)
        order = list(range(SLOTS))
        rng.shuffle(order)
        outcomes = []
        for sequence in (order, order[::-1]):
            xs = [supply] + [0] * (SLOTS - 1)
            if supply:
                expect(f"deposit 0 {supply} 0", supply, xs, "Ok", supply, supply)
            for i in range(1, SLOTS):
                if initial[i]:
                    xs[0] -= initial[i]
                    xs[i] = initial[i]
                    expect(f"vault_send 0 {xs[i]} {i}", supply, xs, "Ok", xs[i], 0)
            if assets > supply:
                expect(f"donate 0 {assets - supply} 0", assets, xs, "Ok", assets - supply, 0)
            if xs != initial:
                raise AssertionError("incorrect partition")
            a = assets
            initial_quotes = []
            payouts = [0] * SLOTS
            for op, slots in (("probe", range(SLOTS + 1)), ("exit", [SLOTS, *sequence])):
                for i in slots:
                    status, paid, burned = quote(a, xs, i)
                    next_xs = xs.copy()
                    if burned:
                        next_xs[i] = 0
                    expect(f"{op} {i} 0 0", a - paid, next_xs, status, paid, burned)
                    if i == SLOTS:
                        continue
                    if op == "probe":
                        initial_quotes.append(paid)
                    else:
                        payouts[i] = paid
                        a, xs = a - paid, next_xs
            gap = assets - sum(initial_quotes)
            if a or any(xs) or not 0 <= gap <= max(active - 1, 0):
                raise AssertionError("liquidation or simultaneous quote bound")
            if any(p < q for p, q in zip(payouts, initial_quotes, strict=True)):
                raise AssertionError("remaining holder lost a whole asset unit")
            max_gap = max(max_gap, gap)
            outcomes.append(payouts)
        differing += outcomes[0] != outcomes[1]
    return rows, counts, max_gap, differing


def main():
    rows, counts, max_gap, differing = build()
    payload = "".join(cmd + "\n" for cmd, _ in rows)
    run = subprocess.run(["cargo", "run", "--locked", "-q", "-p", "ledger",
                          "--example", "ownership"], text=True, input=payload,
                         stdout=subprocess.PIPE, check=True)
    for step, ((cmd, want), got) in enumerate(zip(rows, run.stdout.splitlines(), strict=True)):
        if got != want:
            raise SystemExit(f"seed={SEED} step={step} command={cmd} expected={want} actual={got}")
    print(f"Entitlements seed={SEED} matched={len(rows)} {dict(counts)}")
    print(f"Exit orders portfolios=512 different_allocations={differing} max_gap={max_gap}")


if __name__ == "__main__":
    main()
