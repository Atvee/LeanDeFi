#![no_std]
#![forbid(unsafe_code)]
//! Small extraction target. Option handles single-cause rejections. Amount preserves typed errors.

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
    match credit(x, net) {
        Some(d) => match mul_div(y, net, d, Round::Down) {
            Ok(out) => match (credit(x, gross), debit(y, out)) {
                (Some(a), Some(b)) => Some((a, b)),
                _ => None,
            },
            Err(_) => None,
        },
        None => None,
    }
}

/// Apply a pair of positive or zero deltas without committing a partial issue.
pub fn issue(assets: u64, shares: u64, da: u64, ds: u64) -> Option<(u64, u64)> {
    match (credit(assets, da), credit(shares, ds)) {
        (Some(a), Some(s)) => Some((a, s)),
        _ => None,
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Error {
    Overflow,
    Underflow,
    ZeroDivisor,
    InvalidRate,
    InvalidScale,
    Negative,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Round {
    Down,
    Up,
}

pub type Amount = Result<u64, Error>;
pub const SCALE: u64 = 1_000_000_000;

/// Narrow only after a comparison in the original width.
pub fn narrow(x: u128) -> Amount {
    if x > u64::MAX as u128 {
        Err(Error::Overflow)
    } else {
        Ok(x as u64)
    }
}

/// Apply the selected direction before the checked narrowing step.
fn finish(q: u128, r: u128, round: Round) -> Amount {
    match round {
        Round::Down => narrow(q),
        Round::Up => {
            if r == 0 {
                narrow(q)
            } else {
                match q.checked_add(1) {
                    Some(z) => narrow(z),
                    None => Err(Error::Overflow),
                }
            }
        }
    }
}

/// Evaluate a*b/d without truncating the intermediate product.
pub fn mul_div(a: u64, b: u64, d: u64, round: Round) -> Amount {
    let den = d as u128;
    match (a as u128).checked_mul(b as u128) {
        None => Err(Error::Overflow),
        Some(p) => match (p.checked_div(den), p.checked_rem(den)) {
            (Some(q), Some(r)) => finish(q, r, round),
            _ => Err(Error::ZeroDivisor),
        },
    }
}

pub fn ceil_div(n: u64, d: u64) -> Amount {
    mul_div(n, 1, d, Round::Up)
}

pub fn percent(value: u64, rate: u64, round: Round) -> Amount {
    if rate > 100 {
        return Err(Error::InvalidRate);
    }
    mul_div(value, rate, 100, round)
}

pub fn bps(value: u64, rate: u64, round: Round) -> Amount {
    if rate > 10_000 {
        return Err(Error::InvalidRate);
    }
    mul_div(value, rate, 10_000, round)
}

/// Both inputs and the result have nine decimal places.
pub fn fixed_mul(a: u64, b: u64, round: Round) -> Amount {
    mul_div(a, b, SCALE, round)
}

pub fn fixed_div(a: u64, b: u64, round: Round) -> Amount {
    mul_div(a, SCALE, b, round)
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Swap {
    Invalid,
    Capacity,
    Dust,
    Slippage,
    /// Next input reserve, next output reserve, output amount and retained fee.
    Filled(u64, u64, u64, u64),
}

fn settle_fill(a: u64, b: u64, out: u64, paid: u64, minimum: u64) -> Swap {
    if out == 0 {
        Swap::Dust
    } else if out < minimum {
        Swap::Slippage
    } else {
        Swap::Filled(a, b, out, paid)
    }
}

/// Exact-input transition on positive reserves with the input reserve first.
pub fn swap_input(x: u64, y: u64, gross: u64, fee: u64, minimum: u64) -> Swap {
    if fee >= 10_000 {
        return Swap::Invalid;
    }
    match (credit(x, gross), debit(10_000, fee)) {
        (Some(_), Some(factor)) => match bps(gross, factor, Round::Down) {
            Ok(net) => match swap_core(x, y, gross, net) {
                Some((a, b)) => match (debit(y, b), debit(gross, net)) {
                    (Some(out), Some(paid)) => settle_fill(a, b, out, paid, minimum),
                    _ => Swap::Invalid,
                },
                None => Swap::Capacity,
            },
            Err(_) => Swap::Invalid,
        },
        _ => Swap::Capacity,
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Cost {
    Invalid,
    Capacity,
    Slippage,
    Gross(u64),
}

/// Price a positive output for a positive input reserve, before reserve settlement.
/// The caller still checks whether x + gross can be stored.
pub fn exact_cost(x: u64, y: u64, want: u64, fee: u64, maximum: u64) -> Cost {
    if want == 0 {
        return Cost::Invalid;
    }
    if want >= y {
        return Cost::Invalid;
    }
    if fee >= 10_000 {
        return Cost::Invalid;
    }
    match (debit(y, want), debit(10_000, fee)) {
        (Some(left), Some(factor)) => match mul_div(x, want, left, Round::Up) {
            Ok(net) => match mul_div(net, 10_000, factor, Round::Up) {
                Ok(gross) => {
                    if gross > maximum {
                        Cost::Slippage
                    } else {
                        Cost::Gross(gross)
                    }
                }
                Err(_) => Cost::Capacity,
            },
            Err(_) => Cost::Capacity,
        },
        _ => Cost::Invalid,
    }
}

/// Signed amounts must be nonnegative before interpreting their bits as unsigned.
pub fn unsigned(x: i128) -> Amount {
    if x < 0 {
        Err(Error::Negative)
    } else {
        narrow(x as u128)
    }
}

// Private. The caller bounds both exponents before the lookup.
fn power10(places: u8) -> u64 {
    match places {
        0 => 1,
        1 => 10,
        2 => 100,
        3 => 1_000,
        4 => 10_000,
        5 => 100_000,
        6 => 1_000_000,
        7 => 10_000_000,
        8 => 100_000_000,
        9 => 1_000_000_000,
        10 => 10_000_000_000,
        11 => 100_000_000_000,
        12 => 1_000_000_000_000,
        13 => 10_000_000_000_000,
        14 => 100_000_000_000_000,
        15 => 1_000_000_000_000_000,
        16 => 10_000_000_000_000_000,
        17 => 100_000_000_000_000_000,
        18 => 1_000_000_000_000_000_000,
        _ => 10_000_000_000_000_000_000,
    }
}

/// Convert decimal counts in 0..=19, rounding once at the target precision.
pub fn rescale(value: u64, from: u8, to: u8, round: Round) -> Amount {
    if from > 19 {
        return Err(Error::InvalidScale);
    }
    if to > 19 {
        return Err(Error::InvalidScale);
    }
    mul_div(value, power10(to), power10(from), round)
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Side {
    X,
    Y,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Order {
    /// Gross input and minimum acceptable output.
    Input(u64, u64),
    /// Requested output and maximum affordable input.
    Output(u64, u64),
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Receipt {
    Invalid,
    Capacity,
    Slippage,
    Dust,
    /// Updated X, updated Y, gross input, actual output, retained input fee.
    Filled(u64, u64, u64, u64, u64),
}

// The inverse-price proof guarantees the requested payout is attainable.
// Charge the rounded fee, and keep any forward-quote surplus in the pool.
fn settle_output(x: u64, y: u64, want: u64, fee: u64, maximum: u64) -> Receipt {
    match exact_cost(x, y, want, fee, maximum) {
        Cost::Invalid => Receipt::Invalid,
        Cost::Capacity => Receipt::Capacity,
        Cost::Slippage => Receipt::Slippage,
        Cost::Gross(g) => match (credit(x, g), debit(y, want), bps(g, fee, Round::Up)) {
            (Some(a), Some(b), Ok(paid)) => Receipt::Filled(a, b, g, want, paid),
            _ => Receipt::Capacity,
        },
    }
}

fn execute(x: u64, y: u64, fee: u64, order: Order) -> Receipt {
    match order {
        Order::Input(g, min) => match swap_input(x, y, g, fee, min) {
            Swap::Invalid => Receipt::Invalid,
            Swap::Capacity => Receipt::Capacity,
            Swap::Slippage => Receipt::Slippage,
            Swap::Dust => Receipt::Dust,
            Swap::Filled(a, b, out, paid) => Receipt::Filled(a, b, g, out, paid),
        },
        Order::Output(w, max) => settle_output(x, y, w, fee, max),
    }
}

/// Settle against positive reserves. Always return balances in original X,Y order.
pub fn trade(x: u64, y: u64, fee: u64, side: Side, order: Order) -> Receipt {
    match side {
        Side::X => execute(x, y, fee, order),
        Side::Y => match execute(y, x, fee, order) {
            Receipt::Filled(a, b, g, out, paid) => Receipt::Filled(b, a, g, out, paid),
            other => other,
        },
    }
}

pub const CAP: u64 = u64::MAX;
pub const LOCKED: u64 = 1;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PoolError {
    Invalid,
    Capacity,
    Dust,
    Slippage,
    Insufficient,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Pool {
    x: u64,
    y: u64,
    shares: u64,
    fee: u64,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Fill {
    pub pool: Pool,
    pub input: u64,
    pub output: u64,
    pub fee: u64,
}

mod pool;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum VaultError {
    InvalidTotals,
    Insufficient,
    Dust,
    Overflow,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct Vault {
    assets: u64,
    shares: u64,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Action {
    Deposit(u64),
    Mint(u64),
    Withdraw(u64),
    Redeem(u64),
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Change {
    pub next: Vault,
    pub assets: u64,
    pub shares: u64,
}

mod vault;

/// A protocol snapshot and every circulating share balance, committed together.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Owned<T, const N: usize> {
    state: T,
    balances: [u64; N],
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum PositionError {
    Pool(PoolError),
    Vault(VaultError),
    UnknownOwner,
    InsufficientShares,
    Capacity,
    EmptyVault,
}

pub mod positions;
