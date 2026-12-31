#![no_std]
#![forbid(unsafe_code)]
//! Small extraction target. Every operation has exactly one rejection channel.

/// Reject credits that would exceed the register width.
pub fn credit(balance: u64, amount: u64) -> Option<u64> {
    balance.checked_add(amount)
}

/// Reject overdrafts, including one unit above a positive balance.
pub fn debit(balance: u64, amount: u64) -> Option<u64> {
    balance.checked_sub(amount)
}

/// Reject products that cannot be stored as token units.
pub fn product(units: u64, lots: u64) -> Option<u64> {
    units.checked_mul(lots)
}

/// Floor quotient in whole units. A zero divisor is rejected.
pub fn quotient(units: u64, lots: u64) -> Option<u64> {
    units.checked_div(lots)
}

/// Compute both new balances before committing either. None means no commit.
pub fn transfer(src: u64, dst: u64, amount: u64) -> Option<(u64, u64)> {
    match (debit(src, amount), credit(dst, amount)) {
        (Some(left), Some(right)) => Some((left, right)),
        _ => None,
    }
}

/// Internal swap arithmetic for already validated reserves and fee-adjusted input.
/// Protocol policies (direction, fee selection, dust and capacity) belong to the caller.
pub fn swap_core(x: u64, y: u64, gross: u64, net: u64) -> Option<(u64, u64)> {
    match (credit(x, net), product(y, net)) {
        (Some(d), Some(p)) => match quotient(p, d) {
            Some(out) => match (credit(x, gross), debit(y, out)) {
                (Some(a), Some(b)) => Some((a, b)),
                _ => None,
            },
            None => None,
        },
        _ => None,
    }
}

/// Apply a pair of positive or zero deltas without committing a partial issue.
pub fn issue(assets: u64, shares: u64, da: u64, ds: u64) -> Option<(u64, u64)> {
    match (credit(assets, da), credit(shares, ds)) {
        (Some(a), Some(s)) => Some((a, s)),
        _ => None,
    }
}
