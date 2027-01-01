//! Aggregate synthetic vault operations. The caller enforces share ownership.
use crate::{debit, issue, mul_div, Action, Change, Round, Vault, VaultError as Error};

fn price(n: u64, num: u64, den: u64, round: Round) -> Result<u64, Error> {
    if den == 0 {
        return Ok(n);
    }
    match mul_div(n, num, den, round) {
        Ok(x) => Ok(x),
        Err(_) => Err(Error::Overflow),
    }
}

fn close(a: u64, s: u64, assets: u64, shares: u64) -> Result<Change, Error> {
    match Vault::from_totals(a, s) {
        Err(e) => Err(e),
        Ok(next) => Ok(Change {
            next,
            assets,
            shares,
        }),
    }
}

fn book(pool: Vault, assets: u64, shares: u64, incoming: bool) -> Result<Change, Error> {
    if assets == 0 {
        return Err(Error::Dust);
    }
    if shares == 0 {
        return Err(Error::Dust);
    }
    if incoming {
        match issue(pool.assets, pool.shares, assets, shares) {
            Some((a, s)) => close(a, s, assets, shares),
            None => Err(Error::Overflow),
        }
    } else {
        let a = match debit(pool.assets, assets) {
            None => return Err(Error::Insufficient),
            Some(n) => n,
        };
        match debit(pool.shares, shares) {
            None => Err(Error::Insufficient),
            Some(s) => close(a, s, assets, shares),
        }
    }
}

fn priced(
    pool: Vault,
    assets: Result<u64, Error>,
    shares: Result<u64, Error>,
    incoming: bool,
) -> Result<Change, Error> {
    match assets {
        Err(e) => Err(e),
        Ok(a) => match shares {
            Err(e) => Err(e),
            Ok(s) => book(pool, a, s, incoming),
        },
    }
}

impl Vault {
    /// Initialize or load a trusted state. Only the pair (0, 0) is empty.
    pub fn from_totals(assets: u64, shares: u64) -> Result<Self, Error> {
        if assets == 0 {
            if shares != 0 {
                return Err(Error::InvalidTotals);
            }
        } else if shares == 0 {
            return Err(Error::InvalidTotals);
        }
        Ok(Self { assets, shares })
    }

    pub fn totals(self) -> (u64, u64) {
        (self.assets, self.shares)
    }

    pub fn to_shares(self, assets: u64, r: Round) -> Result<u64, Error> {
        price(assets, self.shares, self.assets, r)
    }

    pub fn to_assets(self, shares: u64, r: Round) -> Result<u64, Error> {
        price(shares, self.assets, self.shares, r)
    }

    /// Quote both legs at the same snapshot and commit both totals together.
    pub fn apply(self, action: Action) -> Result<Change, Error> {
        match action {
            Action::Deposit(a) => priced(self, Ok(a), self.to_shares(a, Round::Down), true),
            Action::Mint(s) => priced(self, self.to_assets(s, Round::Up), Ok(s), true),
            Action::Withdraw(a) => {
                if a > self.assets {
                    return Err(Error::Insufficient);
                }
                priced(self, Ok(a), self.to_shares(a, Round::Up), false)
            }
            Action::Redeem(s) => {
                if s > self.shares {
                    return Err(Error::Insufficient);
                }
                priced(self, self.to_assets(s, Round::Down), Ok(s), false)
            }
        }
    }
}
