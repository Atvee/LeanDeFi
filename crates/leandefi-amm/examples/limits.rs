//! Replay public liquidity requests on independent synthetic snapshots.
use leandefi_amm::{Pool, Side};
use std::io::{self, BufRead};

fn main() {
    for line in io::stdin().lock().lines() {
        let row = line.expect("read fixture");
        let mut fields = row.split_whitespace();
        let op = fields.next().unwrap();
        let mut next = || fields.next().unwrap().parse::<u64>().unwrap();
        let mut pool = Pool::new(next(), next(), next()).unwrap();
        // A successful trade separates the X reserve from the share supply.
        match next() {
            0 => (),
            1 => pool = pool.swap(Side::X, 100, 1).unwrap().pool,
            2 => pool = pool.swap(Side::Y, 100, 1).unwrap().pool,
            _ => panic!("unexpected direction"),
        }
        let n = next();
        let result = match op {
            "mint" => pool.deposit(n, next(), next()),
            "burn" => pool.withdraw(n),
            _ => panic!("expected mint or burn"),
        };
        match result {
            Ok((updated, dx, dy)) => {
                let (x, y, supply, fee) = updated.state();
                println!("{x},{y},{supply},{fee},{dx},{dy}");
            }
            Err(e) => println!("{e:?}"),
        }
    }
}
