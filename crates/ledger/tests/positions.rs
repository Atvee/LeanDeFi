use ledger::positions::*;
use ledger::{Action, Order, Owned, Pool, PositionError as Error, Side, Vault, VaultError};

fn check_pool<const N: usize>(b: Owned<Pool, N>) {
    let (p, xs) = snapshot(b);
    let (x, y, s, _) = p.state();
    assert!(x > 0 && y > 0);
    assert_eq!(xs.map(u128::from).iter().sum::<u128>() + 1, u128::from(s));
}

fn check_vault<const N: usize>(b: Owned<Vault, N>) {
    let (v, xs) = snapshot(b);
    let (a, s) = v.totals();
    assert_eq!(a == 0, s == 0);
    assert_eq!(xs.map(u128::from).iter().sum::<u128>(), u128::from(s));
}

#[test]
fn owner_debit_cannot_spend_other_claims() {
    let b = open_pool::<4>(100, 200, 30, 2).unwrap();
    assert_eq!(snapshot(b).1, [0, 0, 99, 0]);
    let (b, x, y) = provide(b, 1, 10, 10, 20).unwrap();
    assert_eq!((x, y), (10, 20));
    assert_eq!(remove(b, 1, 11), Err(Error::InsufficientShares));
    assert_eq!(remove(b, usize::MAX, 1), Err(Error::UnknownOwner));
    let (b, _, _) = remove(b, 1, 10).unwrap();
    assert_eq!(snapshot(b).1, [0, 0, 99, 0]);
    let (b, _, _) = remove(b, 2, 99).unwrap();
    check_pool(b);
    assert_eq!(snapshot(b).1, [0; 4]);
    assert_eq!(snapshot(b).0.state().2, 1);
}

#[test]
fn trading_never_moves_claims() {
    let b = open_pool::<3>(500, 800, 30, 0).unwrap();
    let (b, _, _) = provide(b, 2, 100, 100, 160).unwrap();
    let (b, _, _, _) = exchange(b, Side::X, Order::Input(100, 1)).unwrap();
    let (b, _, _, _) = exchange(b, Side::Y, Order::Output(7, 50)).unwrap();
    check_pool(b);
    assert_eq!(snapshot(b).1, [499, 0, 100]);
}

#[test]
fn rounded_vault_debits_and_empty_reentry() {
    use Action::*;
    let b = open_vault::<3>();
    assert_eq!(donate(b, 1), Err(Error::EmptyVault));
    let (b, _, _) = transact(b, 2, Deposit(2)).unwrap();
    let (b, _, _) = transact(b, 1, Mint(1)).unwrap();
    let b = donate(b, 7).unwrap();
    assert_eq!(snapshot(b).1, [0, 1, 2]);
    assert_eq!(transact(b, 1, Withdraw(4)), Err(Error::InsufficientShares));
    let (b, a, s) = transact(b, 2, Withdraw(4)).unwrap();
    assert_eq!((a, s), (4, 2));
    assert_eq!(snapshot(b).1, [0, 1, 0]);
    let (b, a, s) = transact(b, 1, Redeem(1)).unwrap();
    assert_eq!((a, s), (6, 1));
    assert_eq!(b, open_vault());
    let (b, _, _) = transact(b, 0, Deposit(1)).unwrap();
    check_vault(b);
    assert_eq!(snapshot(b).1, [1, 0, 0]);
}

#[test]
fn boundary_slots_and_rejection_priority() {
    let m = u64::MAX;
    assert_eq!(open_pool::<0>(2, 1, 0, 0), Err(Error::UnknownOwner));
    let b = open_pool::<1>(m, m, 0, 0).unwrap();
    check_pool(b);
    assert_eq!(snapshot(b).1, [m - 1]);
    let empty = open_vault::<0>();
    assert_eq!(
        transact(empty, 0, Action::Deposit(0)),
        Err(Error::Vault(VaultError::Dust))
    );
    assert_eq!(
        transact(empty, 0, Action::Mint(1)),
        Err(Error::UnknownOwner)
    );
    let (b, _, _) = transact(open_vault::<2>(), 1, Action::Deposit(m)).unwrap();
    check_vault(b);
    assert_eq!(donate(b, 1), Err(Error::Capacity));
    assert_eq!(donate(b, 0), Err(Error::Vault(VaultError::Dust)));
}

#[test]
fn equal_supply_does_not_identify_the_recipient() {
    let b = open_pool::<3>(30, 60, 0, 2).unwrap();
    let (left, _, _) = provide(b, 0, 5, 5, 10).unwrap();
    let (right, _, _) = provide(b, 1, 5, 5, 10).unwrap();
    check_pool(left);
    check_pool(right);
    assert_eq!(snapshot(left).0, snapshot(right).0);
    assert_eq!(snapshot(left).1, [5, 0, 29]);
    assert_eq!(snapshot(right).1, [0, 5, 29]);
}
