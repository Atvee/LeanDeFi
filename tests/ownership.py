"""Account-aware replay against the independent rational protocol references."""
from collections import Counter
from fractions import Fraction
import random
import subprocess

import limits
import quotes
import vault

SEED = 20270101
TRANSFER_SEED = 20270102
TRANSFERS = ("lp_send", "vault_send")
MAX = 2**64 - 1
OPS = ("provide", "remove", "in", "out", "deposit", "mint", "withdraw", "redeem", "donate")


def requests():
    yield "donate", 0, 1, 0
    yield "deposit", 3, 2, 0
    yield "mint", 4, 1, 0
    yield "donate", 0, 7, 0
    yield "withdraw", 4, 4, 0  # Aggregate success, individual refusal.
    yield "withdraw", 3, 4, 0
    yield "redeem", 4, 1, 0
    yield "remove", 3, 9999, 0
    yield "provide", 0, 10000, MAX
    rng = random.Random(SEED)
    for _ in range(8192):
        op, who = rng.choice(OPS), rng.randrange(10)
        n = rng.choice([0, 1, 2, 7, MAX, rng.randrange(1, 501), rng.randrange(1, 5001)])
        if op == "donate" and n == MAX:
            n = 50
        limit = rng.choice([0, 1, n, 500, MAX]) if op == "in" else rng.choice([n, MAX, MAX])
        yield op, who, n, limit


def mixed_requests():
    # Use the final field as destination for sends. Begin with a full cycle
    # so that the live-rate comparison has to stop at an empty supply.
    yield "deposit", 0, 3, 0
    yield "donate", 0, 7, 0
    yield "vault_send", 0, 3, 1
    yield "redeem", 1, 3, 0
    yield "deposit", 0, MAX, 0
    yield "vault_send", 0, MAX, 0
    yield "vault_send", 0, MAX, 7
    yield "redeem", 7, MAX, 0
    yield "lp_send", 3, 9999, 0
    yield "lp_send", 0, 1, 0
    yield "lp_send", 1, 1, 8
    yield "vault_send", 9, 0, 0
    rng = random.Random(TRANSFER_SEED)
    for _ in range(4096):
        op = rng.choice(OPS + TRANSFERS * 4)
        who = rng.randrange(10)
        n = rng.choice([0, 1, 3, 9, rng.randrange(1, 400), MAX])
        if op in TRANSFERS:
            limit = rng.choice([who, rng.randrange(10), rng.randrange(8)])
        else:
            limit = 0 if op == "in" else MAX
            if n == MAX:
                n = 1000
        yield op, who, n, limit


def apply(p, v, lp, vs, op, who, n, limit):
    if op in TRANSFERS:
        accounts = lp if op == "lp_send" else vs
        if max(who, limit) >= len(accounts):
            return "UnknownOwner"
        if n > accounts[who]:
            return "InsufficientShares"
        # Simultaneous signed flows, also valid for coincident indices.
        accounts[:] = [bal + n * ((i == limit) - (i == who))
                       for i, bal in enumerate(accounts)]
        return n, 0, 0
    # Use independent aggregate references, then infer the signed owner change
    # from supply differences. Compute the candidate before touching either book.
    if op == "donate":
        if n == 0:
            return "Vault(Dust)"
        if v[1] == 0:
            return "EmptyVault"
        if v[0] + n > MAX:
            return "Capacity"
        v[0] += n
        return n, 0, 0
    if op in ("in", "out"):
        result = quotes.reference(op, "XY"[who % 2], p[0], p[1], p[3], n, limit)
        if "," not in result:
            return f"Pool({result})"
        x, y, _, _, gross, out, fee = map(int, result.split(","))
        p[:2] = x, y
        return gross, out, fee
    if op in ("provide", "remove"):
        kind = "mint" if op == "provide" else "burn"
        result = limits.expected(p[:3], kind, p[3], n, limit, limit)
        protocol, state, accounts, supply = "Pool", p, lp, 2
    else:
        result = vault.expected(op, *v, n)
        protocol, state, accounts, supply = "Vault", v, vs, 1
    if "," not in result:
        return f"{protocol}({result})"
    if who >= len(accounts):
        return "UnknownOwner"
    *candidate, x, y = map(int, result.split(","))
    next_balance = accounts[who] + candidate[supply] - state[supply]
    if next_balance < 0:
        return "InsufficientShares"
    state[:] = candidate
    accounts[who] = next_balance
    return x, y, 0


def replay(cases, label, seed, required):
    payload = "".join(" ".join(map(str, row)) + "\n" for row in cases)
    run = subprocess.run(["cargo", "run", "--locked", "-q", "-p", "ledger",
                          "--example", "ownership"], text=True, input=payload,
                         stdout=subprocess.PIPE, check=True)
    p, v = [10_000, 20_000, 10_000, 37], [0, 0]
    lp, vs = [0] * 8, [0] * 8
    lp[3] = 9999
    counts = Counter()
    spreads = Counter()
    live_pairs = 0
    stable_claims = 0
    increases = 0
    for step, (row, got) in enumerate(zip(cases, run.stdout.splitlines(), strict=True)):
        a, s = v
        before = vs.copy()
        result = apply(p, v, lp, vs, *row)
        if isinstance(result, str):
            receipt = (result, 0, 0, 0)
            counts[result] += 1
        else:
            receipt = ("Ok", *result)
            counts[row[0]] += 1
        want = ",".join(map(str, (*receipt, *p, *v, *lp, *vs)))
        if got != want or sum(lp) + 1 != p[2] or sum(vs) != v[1]:
            raise SystemExit(f"step={step} request={row} expected={want} actual={got}")
        x, t = map(int, got.split(",")[8:10])
        if s and t:
            live_pairs += 1
            for old, new in zip(before, vs, strict=True):
                if old == new and old:
                    stable_claims += 1
                    prev = int(Fraction(a * old, s))
                    now = int(Fraction(x * new, t))
                    if now < prev:
                        raise SystemExit(f"step={step} fixed holding lost value on {row}")
                    increases += now > prev
            if Fraction(x, t) < Fraction(a, s):
                raise SystemExit(f"step={step} backing fell on {row}")
        op = row[0]
        if s and receipt[0] == "Ok" and op in ("deposit", "mint", "withdraw", "redeem"):
            residual = x * s - a * t
            unit = a if op in ("deposit", "withdraw") else s
            if not 0 <= residual < unit:
                raise SystemExit(f"step={step} residual={residual} unit={unit} on {row}")
            spreads[op] += 1
    for outcome in (*required, "InsufficientShares", "UnknownOwner"):
        if not counts[outcome]:
            raise SystemExit(f"Unexercised outcome {outcome}")
    if len(spreads) != 4:
        raise SystemExit(f"Missing nonempty conversion cases {spreads}")
    print(f"{label} seed={seed} matched={len(cases)} {dict(counts)}")
    print(f"{label} live_pairs={live_pairs} residuals={dict(spreads)}")
    print(f"{label} fixed_positive={stable_claims} increased={increases}")


def main():
    replay(list(requests()), "Ownership", SEED, OPS)
    replay(list(mixed_requests()), "Transfers", TRANSFER_SEED, OPS + TRANSFERS)


if __name__ == "__main__":
    main()
