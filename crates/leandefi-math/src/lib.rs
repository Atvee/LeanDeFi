#![no_std]
#![forbid(unsafe_code)]
//! Token amounts in smallest units. All inexact operations take a rounding direction.

pub use ledger::{
    bps, ceil_div, credit, debit, fixed_div, fixed_mul, issue, mul_div, narrow, percent, product,
    quotient, transfer, Amount, Error, Round, SCALE,
};

pub fn unsigned(x: i128) -> Amount {
    narrow(u128::try_from(x).map_err(|_| Error::Negative)?)
}

/// Decimal counts are restricted to 0..=19. The largest factor fits in u64.
pub fn rescale(value: u64, from: u8, to: u8, round: Round) -> Amount {
    if from > 19 || to > 19 {
        return Err(Error::InvalidScale);
    }
    let factor = 10_u64
        .checked_pow(u32::from(from.abs_diff(to)))
        .ok_or(Error::InvalidScale)?;
    if to >= from {
        product(value, factor).ok_or(Error::Overflow)
    } else {
        mul_div(value, 1, factor, round)
    }
}

#[cfg(test)]
mod tests {
    use super::{Error::*, Round::*, *};

    #[test]
    fn checked_widths() {
        let m = u64::MAX;
        assert_eq!(unsigned(-1), Err(Negative));
        assert_eq!(unsigned(i128::MAX), Err(Overflow));
        assert_eq!(narrow(u128::MAX), Err(Overflow));
        assert_eq!(mul_div(m, m, m, Up), Ok(m));
        assert_eq!(mul_div(m, m, 1, Down), Err(Overflow));
        assert_eq!(mul_div(m, m, 0, Up), Err(ZeroDivisor));
        assert_eq!(ceil_div(m, 2), Ok(1 << 63));
        assert_eq!(ceil_div(0, 0), Err(ZeroDivisor));
        assert_eq!(ceil_div(8, 2), Ok(4));
    }

    #[test]
    fn rates_and_units() {
        assert_eq!(percent(99, 101, Down), Err(InvalidRate));
        assert_eq!(bps(1, 10_001, Down), Err(InvalidRate));
        assert_eq!(bps(1, 1, Up), Ok(1));
        assert_eq!(bps(1, 1, Down), Ok(0));
        assert_eq!(percent(99, 10, Up), Ok(10));
        assert_eq!(rescale(5, 0, 19, Up), Err(Overflow));
        assert_eq!(rescale(0, 20, 20, Down), Err(InvalidScale));
        assert_eq!(rescale(101, 2, 0, Up), Ok(2));
        assert_eq!(rescale(101, 2, 0, Down), Ok(1));
        assert_eq!(fixed_mul(3 * SCALE, SCALE / 2, Down), Ok(3 * SCALE / 2));
        assert_eq!(fixed_div(SCALE, 3 * SCALE, Up), Ok(333_333_334));
        assert_eq!(fixed_div(0, 0, Down), Err(ZeroDivisor));
    }
}
