use ledger::{trade, Order, Receipt, Side};

#[test]
fn exact_output_retains_discrete_surplus_in_both_directions() {
    // A single effective unit buys 33 in the forward quote. Pay only 1.
    let by_input = Order::Input(2, 1);
    let by_output = Order::Output(1, 2);
    let forward = trade(2, 100, 1, Side::X, by_input);
    let exact = trade(2, 100, 1, Side::X, by_output);
    let reverse = trade(100, 2, 1, Side::Y, by_output);
    assert_eq!(forward, Receipt::Filled(4, 67, 2, 33, 1));
    assert_eq!(exact, Receipt::Filled(4, 99, 2, 1, 1));
    assert_eq!(reverse, Receipt::Filled(99, 4, 2, 1, 1));
}

#[test]
fn an_affordable_price_can_still_exceed_reserve_space() {
    let m = u64::MAX;
    let buy = |max| trade(2, m, 0, Side::Y, Order::Output(1, max));
    assert_eq!(buy(m), Receipt::Capacity);
    assert_eq!(buy(m - 1), Receipt::Slippage);
    assert_eq!(
        trade(2, 3, 0, Side::X, Order::Output(0, m)),
        Receipt::Invalid
    );
    assert_eq!(trade(2, 3, 0, Side::X, Order::Input(0, 1)), Receipt::Dust);
}
