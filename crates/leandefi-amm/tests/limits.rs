use leandefi_amm::{Error, Pool, Side};

#[test]
fn mint_checks_price_width_then_slippage_then_balance_width() {
    let m = u64::MAX;
    let p = Pool::new(2, m, 37).unwrap();
    assert_eq!(p.deposit(0, 0, 0), Err(Error::Dust));
    assert_eq!(p.deposit(m, 0, 0), Err(Error::Capacity));
    assert_eq!(p.deposit(3, 0, 0), Err(Error::Capacity));
    assert_eq!(p.deposit(1, 1, 0), Err(Error::Slippage));
    assert_eq!(p.deposit(1, m, m), Err(Error::Capacity));
    assert_eq!(p.state(), (2, m, 2, 37));
}

#[test]
fn rounded_contributions_are_inclusive_limits() {
    let p = Pool::new(3, 7, 37).unwrap();
    assert_eq!(p.deposit(2, 1, 5), Err(Error::Slippage));
    assert_eq!(p.deposit(2, 2, 4), Err(Error::Slippage));
    let (q, dx, dy) = p.deposit(2, 2, 5).unwrap();
    assert_eq!((dx, dy), (2, 5));
    assert_eq!(q.state(), (5, 12, 5, 37));
    let (r, ax, ay) = q.withdraw(2).unwrap();
    assert_eq!((ax, ay), (2, 4));
    assert_eq!(r.state(), (3, 8, 3, 37));
}

#[test]
fn burn_rejects_either_zero_leg_and_preserves_one_share() {
    let p = Pool::new(100, 100, 0).unwrap();
    for side in [Side::X, Side::Y] {
        let q = p.swap(side, 100, 50).unwrap().pool;
        assert_eq!(q.withdraw(0), Err(Error::Dust));
        assert_eq!(q.withdraw(1), Err(Error::Dust));
        assert_eq!(q.withdraw(100), Err(Error::Insufficient));
        assert_eq!(q.withdraw(u64::MAX), Err(Error::Insufficient));
        let (r, _, _) = q.withdraw(99).unwrap();
        let (x, y, shares, fee) = r.state();
        assert!(x > 0 && y > 0);
        assert_eq!((shares, fee), (1, 0));
        assert_eq!(r.withdraw(1), Err(Error::Insufficient));
    }
}
