//! Batch interface for the independent exact-in and exact-out reference tests.
use leandefi_amm::{Pool, Side};
use std::io::{self, BufRead};

fn main() {
    for line in io::stdin().lock().lines() {
        let row = line.expect("read fixture");
        let mut fields = row.split_whitespace();
        let op = fields.next().unwrap();
        let side = match fields.next().unwrap() {
            "X" => Side::X,
            "Y" => Side::Y,
            _ => panic!("expected X or Y"),
        };
        let mut next = || fields.next().unwrap().parse::<u64>().unwrap();
        let pool = Pool::new(next(), next(), next()).unwrap();
        let (amount, limit) = (next(), next());
        let result = match op {
            "in" => pool.swap(side, amount, limit),
            "out" => pool.exact_out(side, amount, limit),
            _ => panic!("expected in or out"),
        };
        match result {
            Err(e) => println!("{e:?}"),
            Ok(fill) => {
                let (x, y, shares, fee) = fill.pool.state();
                let (input, output, paid) = (fill.input, fill.output, fill.fee);
                println!("{x},{y},{shares},{fee},{input},{output},{paid}");
            }
        }
    }
}
