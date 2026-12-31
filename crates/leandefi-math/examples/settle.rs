use leandefi_math::{bps, transfer, Round};

fn main() {
    let mut accounts = (10_000, 0);
    for request in [3000, 8000, 7000, 0] {
        let next = transfer(accounts.0, accounts.1, request);
        let committed = next.is_some();
        accounts = next.unwrap_or(accounts);
        println!("units={request} accepted={committed} balances={accounts:?}");
    }
    let fee = bps(accounts.1, 30, Round::Up).unwrap();
    println!("Separate illustrative fee in units: {fee}");
}
