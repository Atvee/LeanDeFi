#![forbid(unsafe_code)]
//! Aggregate accounting for synthetic units. Share authorization is an external precondition.

use leandefi_math::{debit, issue, mul_div, Round};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Error {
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

impl Vault {
    /// For initialization or loading a trusted state. Empty means both values are zero.
    pub fn from_totals(assets: u64, shares: u64) -> Result<Self, Error> {
        if (assets == 0) != (shares == 0) {
            return Err(Error::InvalidTotals);
        }
        Ok(Self { assets, shares })
    }

    pub fn totals(self) -> (u64, u64) {
        (self.assets, self.shares)
    }

    pub fn to_shares(self, assets: u64, r: Round) -> Result<u64, Error> {
        if self.assets == 0 {
            return Ok(assets);
        }
        mul_div(assets, self.shares, self.assets, r).map_err(|_| Error::Overflow)
    }

    pub fn to_assets(self, shares: u64, r: Round) -> Result<u64, Error> {
        if self.shares == 0 {
            return Ok(shares);
        }
        mul_div(shares, self.assets, self.shares, r).map_err(|_| Error::Overflow)
    }

    /// Both sides are computed from the same snapshot and committed together.
    pub fn apply(self, action: Action) -> Result<Change, Error> {
        use Action::*;
        let (assets, shares) = match action {
            Deposit(a) => (a, self.to_shares(a, Round::Down)?),
            Mint(s) => (self.to_assets(s, Round::Up)?, s),
            Withdraw(a) if a <= self.assets => (a, self.to_shares(a, Round::Up)?),
            Redeem(s) if s <= self.shares => (self.to_assets(s, Round::Down)?, s),
            _ => return Err(Error::Insufficient),
        };
        if assets == 0 || shares == 0 {
            return Err(Error::Dust);
        }
        let (a, s) = match action {
            Deposit(_) | Mint(_) => {
                issue(self.assets, self.shares, assets, shares).ok_or(Error::Overflow)?
            }
            Withdraw(_) | Redeem(_) => (
                debit(self.assets, assets).ok_or(Error::Insufficient)?,
                debit(self.shares, shares).ok_or(Error::Insufficient)?,
            ),
        };
        Ok(Change {
            next: Self::from_totals(a, s)?,
            assets,
            shares,
        })
    }
}
