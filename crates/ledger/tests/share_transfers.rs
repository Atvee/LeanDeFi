use ledger::positions::*;
use ledger::{Action, PositionError as Error};

#[test]
fn transfer_preserves_the_protocol_and_unrelated_accounts() {
    let b = open_pool::<4>(100, 300, 37, 1).unwrap();
    let (b, _, _) = provide(b, 3, 20, 20, 60).unwrap();
    let c = transfer_shares(b, 1, 2, 60).unwrap();
    assert_eq!(snapshot(c).0, snapshot(b).0);
    assert_eq!(snapshot(c).1, [0, 39, 60, 20]);
    assert_eq!(transfer_shares(c, 2, 1, 60), Ok(b));
    let (c, _, _) = remove(c, 2, 60).unwrap();
    assert_eq!(snapshot(c).1, [0, 39, 0, 20]);
    assert_eq!(snapshot(c).0.state().2, 60);
    assert_eq!(transfer_shares(c, 1, 3, 40), Err(Error::InsufficientShares));
}

#[test]
fn self_transfer_is_funded_and_zero_still_checks_indices() {
    let b = open_pool::<2>(2, 1, 0, 0).unwrap();
    assert_eq!(transfer_shares(b, 0, 0, 1), Ok(b));
    assert_eq!(transfer_shares(b, 1, 0, 0), Ok(b));
    assert_eq!(transfer_shares(b, 0, 0, 2), Err(Error::InsufficientShares));
    assert_eq!(transfer_shares(b, 1, 2, 1), Err(Error::UnknownOwner));
    assert_eq!(transfer_shares(b, 2, 0, 0), Err(Error::UnknownOwner));
    assert_eq!(
        transfer_shares(b, 0, usize::MAX, 0),
        Err(Error::UnknownOwner)
    );
    let z = open_vault::<0>();
    assert_eq!(transfer_shares(z, 0, 0, 0), Err(Error::UnknownOwner));
}

#[test]
fn maximum_supply_can_move_and_return_without_overflow() {
    let m = u64::MAX;
    let (b, _, _) = transact(open_vault::<3>(), 0, Action::Deposit(m)).unwrap();
    assert_eq!(transfer_shares(b, 0, 0, m), Ok(b));
    let c = transfer_shares(b, 0, 2, m).unwrap();
    assert_eq!(snapshot(c).1, [0, 0, m]);
    let d = transfer_shares(c, 2, 0, 1).unwrap();
    assert_eq!(transfer_shares(d, 2, 0, m - 1), Ok(b));
    let (empty, assets, _) = transact(c, 2, Action::Redeem(m)).unwrap();
    assert_eq!(assets, m);
    assert_eq!(empty, open_vault());
}

#[test]
fn only_a_full_exit_can_reset_this_rate() {
    let (b, _, _) = transact(open_vault::<2>(), 0, Action::Deposit(3)).unwrap();
    let b = donate(b, 7).unwrap();
    let c = transfer_shares(b, 0, 1, 3).unwrap();
    assert_eq!(snapshot(c).0.totals(), (10, 3));
    let (v, x, _) = transact(c, 1, Action::Redeem(3)).unwrap();
    assert_eq!(x, 10);
    let (again, _, _) = transact(v, 0, Action::Deposit(1)).unwrap();
    assert_eq!(snapshot(again).0.totals(), (1, 1));
}
