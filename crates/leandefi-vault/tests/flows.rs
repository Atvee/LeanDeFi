use leandefi_math::Round;
use leandefi_vault::{Action::*, Error, Vault};

#[test]
fn empty_dust_and_full_exit() {
    let v = Vault::default();
    assert_eq!(v.apply(Withdraw(1)), Err(Error::Insufficient));
    assert_eq!(v.apply(Redeem(0)), Err(Error::Dust));
    assert_eq!(v.apply(Deposit(20)).unwrap().next.totals(), (20, 20));
    assert_eq!(v.apply(Mint(20)).unwrap().next.totals(), (20, 20));
    assert_eq!(Vault::from_totals(1, 0), Err(Error::InvalidTotals));
    let p = Vault::from_totals(10, 3).unwrap();
    assert_eq!(p.apply(Deposit(1)), Err(Error::Dust));
    assert_eq!(p.apply(Withdraw(9)), Err(Error::InvalidTotals));
    assert_eq!(p.apply(Withdraw(10)).unwrap().next, v);
    assert_eq!(p.apply(Redeem(3)).unwrap().next, v);
    let top = Vault::from_totals(u64::MAX, 1).unwrap();
    assert_eq!(top.apply(Mint(1)), Err(Error::Overflow));
}

#[test]
fn direction_and_conservation() {
    let v = Vault::from_totals(10, 3).unwrap();
    assert_eq!(v.apply(Deposit(4)).unwrap().shares, 1);
    assert_eq!(v.apply(Mint(1)).unwrap().assets, 4);
    assert_eq!(v.apply(Withdraw(4)).unwrap().shares, 2);
    assert_eq!(v.apply(Redeem(1)).unwrap().assets, 3);
    for a in 1..=32 {
        for s in 1..=32 {
            let p = Vault::from_totals(a, s).unwrap();
            for n in 1..=32 {
                let expected = (n * s) / a;
                assert_eq!(p.to_shares(n, Round::Down), Ok(expected));
                assert_eq!(p.to_assets(n, Round::Up), Ok((n * a).div_ceil(s)));
                if let Ok(c) = p.apply(Deposit(n)) {
                    assert_eq!(c.next.totals(), (a + n, s + expected));
                    let value = c.next.to_assets(c.shares, Round::Down).unwrap();
                    assert!(value <= n);
                    if value > 0 {
                        let out = c.next.apply(Redeem(c.shares)).unwrap();
                        assert_eq!(out.next.totals(), (a + n - value, s));
                    } else {
                        assert_eq!(c.next.apply(Redeem(c.shares)), Err(Error::Dust));
                    }
                }
            }
        }
    }
}
