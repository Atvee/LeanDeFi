#![forbid(unsafe_code)]
//! Isolated two-token pool. LP supply is aggregate. The caller owns the ledger of positions.

use leandefi_math::{credit, debit, mul_div, Round};

pub const CAP: u64 = u64::MAX;
pub const LOCKED: u64 = 1;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Error {
    Invalid,
    Capacity,
    Dust,
    Slippage,
    Insufficient,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Side {
    X,
    Y,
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

fn add(a: u64, b: u64) -> Result<u64, Error> {
    credit(a, b).ok_or(Error::Capacity)
}

fn sub(a: u64, b: u64) -> Result<u64, Error> {
    debit(a, b).ok_or(Error::Insufficient)
}

fn positive(n: u64) -> Result<u64, Error> {
    if n == 0 {
        Err(Error::Dust)
    } else {
        Ok(n)
    }
}

fn ratio(a: u64, b: u64, d: u64, r: Round) -> Result<u64, Error> {
    mul_div(a, b, d, r).map_err(|_| Error::Capacity)
}

impl Pool {
    /// The initial LP unit is one unit of X. One share stays locked forever.
    pub fn new(x: u64, y: u64, fee: u64) -> Result<Self, Error> {
        if x <= LOCKED || y == 0 || fee >= 10_000 {
            return Err(Error::Invalid);
        }
        Ok(Self {
            x,
            y,
            shares: x,
            fee,
        })
    }

    pub fn state(&self) -> (u64, u64, u64, u64) {
        (self.x, self.y, self.shares, self.fee)
    }

    fn orient(mut self, side: Side) -> Self {
        if side == Side::Y {
            std::mem::swap(&mut self.x, &mut self.y);
        }
        self
    }

    /// Quotation is a pure proposed transition. Commit by retaining the returned pool.
    pub fn quote(self, side: Side, input: u64) -> Result<Fill, Error> {
        self.swap(side, input, 0)
    }

    pub fn swap(self, side: Side, input: u64, min: u64) -> Result<Fill, Error> {
        let p = self.orient(side);
        match ledger::swap_input(p.x, p.y, input, p.fee, min) {
            ledger::Swap::Filled(x, y, output, fee) => Ok(Fill {
                pool: Self { x, y, ..p }.orient(side),
                input,
                output,
                fee,
            }),
            ledger::Swap::Invalid => Err(Error::Invalid),
            ledger::Swap::Capacity => Err(Error::Capacity),
            ledger::Swap::Dust => Err(Error::Dust),
            ledger::Swap::Slippage => Err(Error::Slippage),
        }
    }

    /// Find the minimum gross input, retaining any discrete surplus in the pool.
    pub fn exact_out(self, side: Side, want: u64, max: u64) -> Result<Fill, Error> {
        let p = self.orient(side);
        let gross = match ledger::exact_cost(p.x, p.y, want, p.fee, max) {
            ledger::Cost::Gross(g) => g,
            ledger::Cost::Invalid => return Err(Error::Invalid),
            ledger::Cost::Capacity => return Err(Error::Capacity),
            ledger::Cost::Slippage => return Err(Error::Slippage),
        };
        let y = sub(p.y, want)?;
        let mut fill = self.swap(side, gross, want)?;
        fill.output = want;
        let x = add(p.x, gross)?;
        fill.pool = Self { x, y, ..p }.orient(side);
        Ok(fill)
    }

    /// Mint exactly m shares, charging both inputs with ceiling rounding.
    pub fn deposit(self, m: u64, max_x: u64, max_y: u64) -> Result<(Self, u64, u64), Error> {
        let shares = add(self.shares, positive(m)?)?;
        let dx = ratio(self.x, m, self.shares, Round::Up)?;
        let dy = ratio(self.y, m, self.shares, Round::Up)?;
        if dx > max_x || dy > max_y {
            return Err(Error::Slippage);
        }
        let x = add(self.x, dx)?;
        let y = add(self.y, dy)?;
        let pool = Self {
            x,
            y,
            shares,
            ..self
        };
        Ok((pool, dx, dy))
    }

    /// Burn authorized circulating shares. A zero leg is rejected.
    pub fn withdraw(self, burn: u64) -> Result<(Self, u64, u64), Error> {
        let shares = sub(self.shares, positive(burn)?)?;
        if shares < LOCKED {
            return Err(Error::Insufficient);
        }
        let dx = positive(ratio(self.x, burn, self.shares, Round::Down)?)?;
        let dy = positive(ratio(self.y, burn, self.shares, Round::Down)?)?;
        let x = sub(self.x, dx)?;
        let y = sub(self.y, dy)?;
        let pool = Self {
            x,
            y,
            shares,
            ..self
        };
        Ok((pool, dx, dy))
    }
}
