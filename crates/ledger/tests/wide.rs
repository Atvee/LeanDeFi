use ledger::{bps, ceil_div, fixed_div, fixed_mul, mul_div, narrow, percent};
use ledger::{Error::*, Round::*, SCALE};

#[test]
fn rounding_alone_can_exceed_the_output_width() {
    let m = u64::MAX;
    // (m - 1)^2 = m * (m - 2) + 1. The floor fits exactly.
    assert_eq!(mul_div(m - 1, m - 1, m - 2, Down), Ok(m));
    assert_eq!(mul_div(m - 1, m - 1, m - 2, Up), Err(Overflow));
    assert_eq!(mul_div(m, m, m, Up), Ok(m));
    assert_eq!(mul_div(m, m, m - 1, Down), Err(Overflow));
    assert_eq!(narrow(u128::from(m)), Ok(m));
    assert_eq!(narrow(u128::from(m) + 1), Err(Overflow));
    assert_eq!(narrow(u128::MAX), Err(Overflow));
}

#[test]
fn exact_errors_and_rate_boundaries() {
    let m = u64::MAX;
    for mode in [Down, Up] {
        assert_eq!(mul_div(m, m, 0, mode), Err(ZeroDivisor));
        assert_eq!(mul_div(0, 0, 0, mode), Err(ZeroDivisor));
        assert_eq!(mul_div(m, 0, 1, mode), Ok(0));
        assert_eq!(percent(m, 100, mode), Ok(m));
        assert_eq!(percent(m, 101, mode), Err(InvalidRate));
        assert_eq!(bps(m, 10_000, mode), Ok(m));
        assert_eq!(bps(0, 10_001, mode), Err(InvalidRate));
        assert_eq!(fixed_mul(m, SCALE, mode), Ok(m));
        assert_eq!(fixed_div(m, SCALE, mode), Ok(m));
        assert_eq!(fixed_div(m, 1, mode), Err(Overflow));
    }
    assert_eq!(ceil_div(m, m), Ok(1));
    assert_eq!(ceil_div(m, 0), Err(ZeroDivisor));
}

#[test]
fn fee_and_effective_input_reconcile() {
    for amount in [0, 1, 3, 10_000, u64::MAX / 2, u64::MAX] {
        for rate in 0..=10_000 {
            let retained = bps(amount, rate, Up).unwrap();
            let effective = bps(amount, 10_000 - rate, Down).unwrap();
            assert_eq!(retained.checked_add(effective), Some(amount));
        }
    }
}
