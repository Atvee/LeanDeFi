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
    match debit(src, amount) {
        None => None,
        Some(left) => match credit(dst, amount) {
            None => None,
            Some(right) => Some((left, right)),
        },
    }
}
