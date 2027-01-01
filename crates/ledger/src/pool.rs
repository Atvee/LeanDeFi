//! Public pool methods. The facade re-exports these exact definitions.
use crate::{credit, debit, issue, mul_div, trade, Fill, Order, Pool, PoolError as Error};
use crate::{Receipt, Round, Side, LOCKED};

impl Pool {
    /// The initial LP unit is one unit of X. One share stays locked forever.
    pub fn new(x: u64, y: u64, fee: u64) -> Result<Self, Error> {
        if x <= LOCKED {
            return Err(Error::Invalid);
        }
        if y == 0 {
            return Err(Error::Invalid);
        }
        if fee >= 10_000 {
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

    fn settle(self, side: Side, order: Order) -> Result<Fill, Error> {
        match trade(self.x, self.y, self.fee, side, order) {
            Receipt::Filled(x, y, input, output, fee) => Ok(Fill {
                pool: Self { x, y, ..self },
                input,
                output,
                fee,
            }),
            Receipt::Invalid => Err(Error::Invalid),
            Receipt::Capacity => Err(Error::Capacity),
            Receipt::Slippage => Err(Error::Slippage),
            Receipt::Dust => Err(Error::Dust),
        }
    }

    /// Quotation is a pure proposed transition. Commit by retaining the returned pool.
    pub fn quote(self, side: Side, input: u64) -> Result<Fill, Error> {
        self.swap(side, input, 0)
    }

    pub fn swap(self, side: Side, input: u64, min: u64) -> Result<Fill, Error> {
        self.settle(side, Order::Input(input, min))
    }

    /// Find the minimum gross input, retaining any discrete surplus in the pool.
    pub fn exact_out(self, side: Side, want: u64, max: u64) -> Result<Fill, Error> {
        self.settle(side, Order::Output(want, max))
    }

    /// Mint exactly m shares, charging both inputs with ceiling rounding.
    pub fn deposit(self, m: u64, max_x: u64, max_y: u64) -> Result<(Self, u64, u64), Error> {
        if m == 0 {
            return Err(Error::Dust);
        }
        let shares = match credit(self.shares, m) {
            Some(s) => s,
            None => return Err(Error::Capacity),
        };
        let dx = match mul_div(self.x, m, self.shares, Round::Up) {
            Ok(x) => x,
            Err(_) => return Err(Error::Capacity),
        };
        let dy = match mul_div(self.y, m, self.shares, Round::Up) {
            Ok(y) => y,
            Err(_) => return Err(Error::Capacity),
        };
        if dx > max_x {
            return Err(Error::Slippage);
        }
        if dy > max_y {
            return Err(Error::Slippage);
        }
        match issue(self.x, self.y, dx, dy) {
            Some((x, y)) => Ok((
                Self {
                    x,
                    y,
                    shares,
                    ..self
                },
                dx,
                dy,
            )),
            None => Err(Error::Capacity),
        }
    }

    /// Burn authorized circulating shares while preserving the locked unit.
    pub fn withdraw(self, burn: u64) -> Result<(Self, u64, u64), Error> {
        if burn == 0 {
            return Err(Error::Dust);
        }
        if burn >= self.shares {
            return Err(Error::Insufficient);
        }
        let dx = match mul_div(self.x, burn, self.shares, Round::Down) {
            Ok(x) => x,
            Err(_) => return Err(Error::Capacity),
        };
        let dy = match mul_div(self.y, burn, self.shares, Round::Down) {
            Ok(y) => y,
            Err(_) => return Err(Error::Capacity),
        };
        if dx == 0 {
            return Err(Error::Dust);
        }
        if dy == 0 {
            return Err(Error::Dust);
        }
        match (
            debit(self.shares, burn),
            debit(self.x, dx),
            debit(self.y, dy),
        ) {
            (Some(shares), Some(x), Some(y)) => Ok((
                Self {
                    x,
                    y,
                    shares,
                    ..self
                },
                dx,
                dy,
            )),
            _ => Err(Error::Insufficient),
        }
    }
}
