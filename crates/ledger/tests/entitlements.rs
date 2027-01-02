use ledger::positions::*;
use ledger::{Action, PositionError, VaultError};

#[test]
fn check_slot_before_dust() {
    let b = open_vault::<2>();
    let dust = Err(PositionError::Vault(VaultError::Dust));
    assert_eq!(redeem_all(b, 0), dust);
    assert_eq!(redeem_all(b, usize::MAX), Err(PositionError::UnknownOwner));
    let empty = open_vault::<0>();
    assert_eq!(redeem_all(empty, 0), Err(PositionError::UnknownOwner));
    let (b, _, _) = transact(b, 0, Action::Deposit(1)).unwrap();
    assert_eq!(redeem_all(b, 1), dust);
}

#[test]
fn redeem_in_shares_at_the_current_price() {
    let (b, _, _) = transact(open_vault::<3>(), 2, Action::Deposit(3)).unwrap();
    let b = transfer_shares(b, 2, 0, 1).unwrap();
    let b = donate(b, 7).unwrap();
    let (q, assets, shares) = redeem_all(b, 2).unwrap();
    assert_eq!((assets, shares), (6, 2));
    assert_eq!(snapshot(q).0.totals(), (4, 1));
    assert_eq!(snapshot(q).1, [1, 0, 0]);
    assert_eq!(redeem_all(q, 0), Ok((open_vault(), 4, 1)));
    let (r, paid, _) = redeem_all(b, 0).unwrap();
    assert_eq!(paid, 3);
    assert_eq!(redeem_all(r, 2), Ok((open_vault(), 7, 2)));
}

#[test]
fn single_snapshot_shortfall_can_reach_active_count_minus_one() {
    let (b, _, _) = transact(open_vault::<5>(), 0, Action::Deposit(4)).unwrap();
    let mut b = donate(b, 3).unwrap();
    for i in 1..4 {
        b = transfer_shares(b, 0, i, 1).unwrap();
    }
    let mut payouts = [0; 4];
    for (i, out) in payouts.iter_mut().enumerate() {
        *out = redeem_all(b, i).unwrap().1;
    }
    assert_eq!(payouts, [1, 1, 1, 1]);
    assert_eq!(snapshot(b).0.totals(), (7, 4));
    let mut actual = [0; 4];
    for (i, out) in actual.iter_mut().enumerate() {
        let (q, paid, _) = redeem_all(b, i).unwrap();
        *out = paid;
        b = q;
    }
    assert_eq!(actual, [1, 2, 2, 2]);
    assert_eq!(b, open_vault());
}

#[test]
fn one_share_left_at_word_limit() {
    let m = u64::MAX;
    let (b, _, _) = transact(open_vault::<2>(), 0, Action::Mint(m - 1)).unwrap();
    let b = transfer_shares(b, 0, 1, 1).unwrap();
    let b = donate(b, 1).unwrap();
    let (q, paid, burned) = redeem_all(b, 0).unwrap();
    assert_eq!((paid, burned), (m - 2, m - 2));
    assert_eq!(snapshot(q).0.totals(), (2, 1));
    assert_eq!(redeem_all(q, 1), Ok((open_vault(), 2, 1)));
}

#[test]
fn completion_requires_exactly_the_initially_funded_slots_to_be_visited() {
    // Enumerate all subsets of three funded holders. Slot 3 is always invalid.
    let mut schedules = 0;
    for mask in 0..8 {
        let mut start = open_vault::<3>();
        for (owner, weight) in [1, 2, 3].into_iter().enumerate() {
            if mask & (1 << owner) != 0 {
                start = transact(start, owner, Action::Deposit(weight)).unwrap().0;
            }
        }
        if mask != 0 {
            start = donate(start, 7).unwrap();
        }
        let (vault, initial) = snapshot(start);
        let (assets, supply) = vault.totals();
        for length in 0..=4 {
            for mut code in 0..4_usize.pow(length) {
                let mut book = start;
                let mut visited = 0;
                let (mut paid, mut burned) = (0, 0);
                for _ in 0..length {
                    let i = code % 4;
                    code /= 4;
                    let bit = 1 << i;
                    let call = redeem_all(book, i);
                    if i == 3 {
                        assert_eq!(call, Err(PositionError::UnknownOwner));
                    } else if mask & !visited & bit == 0 {
                        assert_eq!(call, Err(PositionError::Vault(VaultError::Dust)));
                    } else {
                        let (next, u, v) = call.unwrap();
                        assert_eq!(v, initial[i]);
                        assert!(u >= v);
                        book = next;
                        paid += u;
                        burned += v;
                    }
                    visited |= bit;
                }
                let (state, remaining) = snapshot(book);
                for (j, h) in initial.into_iter().enumerate() {
                    let expected = if visited & (1 << j) == 0 { h } else { 0 };
                    assert_eq!(remaining[j], expected);
                }
                let covered = mask & !visited == 0;
                assert_eq!(state.totals(), (assets - paid, supply - burned));
                assert_eq!(state.totals() == (0, 0), covered);
                assert_eq!((paid, burned) == (assets, supply), covered);
                schedules += 1;
            }
        }
    }
    assert_eq!(schedules, 2728);
}
