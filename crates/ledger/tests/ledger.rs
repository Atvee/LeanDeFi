use ledger::{credit, debit, product, quotient, transfer};

#[test]
fn boundary_cases() {
    let top = u64::MAX;
    assert_eq!(credit(top, 0), Some(top));
    assert_eq!(credit(top, 1), None);
    assert_eq!(debit(top, top), Some(0));
    assert_eq!(debit(0, 1), None);
    assert_eq!(product(top, 2), None);
    assert_eq!(product(0, top), Some(0));
    assert_eq!(quotient(top, 0), None);
    assert_eq!(quotient(7, 3), Some(2));
    assert_eq!(transfer(0, top, 0), Some((0, top)));
    assert_eq!(transfer(2, top, 1), None);
    assert_eq!(transfer(0, 0, 1), None);
    assert_eq!(transfer(top, 0, top), Some((0, top)));
}

#[test]
fn histories_conserve_the_full_issuance() {
    let mut s = (u64::MAX, 1_u64);
    let total = |(a, b): (u64, u64)| u128::from(a) + u128::from(b);
    let initial = total(s);
    let mut seed = 0x9e37_79b9_7f4a_7c15_u64;
    for _ in 0..10_000 {
        seed ^= seed << 13;
        seed ^= seed >> 7;
        seed ^= seed << 17;
        let step = transfer(s.0, s.1, seed);
        assert_eq!(step.is_some(), seed <= s.0 && seed <= u64::MAX - s.1);
        if let Some((left, right)) = step {
            assert_eq!(left + seed, s.0);
            assert_eq!(right - seed, s.1);
            s = (left, right);
        }
        assert_eq!(total(s), initial);
        s = (s.1, s.0);
    }
}

#[test]
fn swap_edges() {
    assert_eq!(ledger::swap_core(100, 100, 10, 10), Some((110, 91)));
    assert_eq!(ledger::swap_core(0, 100, 0, 0), None);
    assert_eq!(ledger::swap_core(u64::MAX, 1, 1, 0), None);
    let m = u64::MAX;
    assert_eq!(ledger::swap_core(1, m, 2, 2), Some((3, m / 3)));
}

#[test]
fn fee_and_minimum_policy() {
    use ledger::{swap_input, Swap::*};
    let m = u64::MAX;
    assert_eq!(swap_input(m, 100, 1, 10_000, 1), Invalid);
    assert_eq!(swap_input(m, 100, 1, 9_999, 1), Capacity);
    assert_eq!(swap_input(m, 100, 0, 0, 1), Dust);
    assert_eq!(swap_input(100, 100, 1, 1, 1), Dust);
    assert_eq!(swap_input(100, 100, 10, 30, 9), Slippage);
    assert_eq!(swap_input(100, 100, 10, 30, 8), Filled(110, 92, 8, 1));
}

#[test]
fn inverse_limits_and_overflow() {
    use ledger::{exact_cost, Cost::*};
    let m = u64::MAX;
    assert_eq!(exact_cost(100, 100, 0, 30, m), Invalid);
    assert_eq!(exact_cost(100, 100, 100, 0, m), Invalid);
    assert_eq!(exact_cost(100, 100, 1, 10_000, m), Invalid);
    assert_eq!(exact_cost(100, 100, 8, 30, 10), Gross(10));
    assert_eq!(exact_cost(100, 100, 8, 30, 9), Slippage);
    assert_eq!(exact_cost(m, 3, 2, 0, m), Capacity);
    assert_eq!(exact_cost(m, 2, 1, 1, m), Capacity);
    assert_eq!(exact_cost(m, 2, 1, 0, m), Gross(m));
}
