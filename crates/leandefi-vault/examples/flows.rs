//! Evaluate one independent vault request per line.
use leandefi_vault::{Action, Vault};
use std::io::{self, BufRead};

fn main() {
    for line in io::stdin().lock().lines() {
        let row = line.expect("read fixture");
        let mut fields = row.split_whitespace();
        let op = fields.next().unwrap();
        let mut next = || fields.next().unwrap().parse::<u64>().unwrap();
        let state = Vault::from_totals(next(), next());
        let n = next();
        let action = match op {
            "deposit" => Action::Deposit(n),
            "mint" => Action::Mint(n),
            "withdraw" => Action::Withdraw(n),
            "redeem" => Action::Redeem(n),
            _ => panic!("unexpected request"),
        };
        match state.and_then(|v| v.apply(action)) {
            Ok(c) => {
                let (assets, shares) = c.next.totals();
                println!("{assets},{shares},{},{}", c.assets, c.shares);
            }
            Err(e) => println!("{e:?}"),
        }
    }
}
