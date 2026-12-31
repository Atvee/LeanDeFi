//! Line-oriented runner for tests/differential.py. Only accepts test fixtures.
use leandefi_math::{bps, credit, debit, fixed_div, fixed_mul, mul_div, product, quotient};
use leandefi_math::{percent, rescale, transfer, Amount, Error, Round};
use std::io::{self, BufRead};

fn encode(x: Amount) -> String {
    match x {
        Ok(n) => n.to_string(),
        Err(e) => format!("{e:?}"),
    }
}

fn main() {
    for line in io::stdin().lock().lines() {
        let line = line.expect("read case");
        let mut fields = line.split_whitespace();
        let op = fields.next().expect("operation");
        if op == "unsigned" {
            let signed = fields.next().unwrap().parse::<i128>().unwrap();
            println!("{}", encode(leandefi_math::unsigned(signed)));
            continue;
        }
        let mut next = || fields.next().unwrap().parse::<u64>().unwrap();
        let (x, y, d, up) = (next(), next(), next(), next());
        let round = if up == 0 { Round::Down } else { Round::Up };
        let result = match op {
            "add" => credit(x, y).ok_or(Error::Overflow),
            "sub" => debit(x, y).ok_or(Error::Underflow),
            "mul" => product(x, y).ok_or(Error::Overflow),
            "div" => quotient(x, y).ok_or(Error::ZeroDivisor),
            "narrow" => leandefi_math::narrow((u128::from(x) << 64) | u128::from(y)),
            "ceil" => leandefi_math::ceil_div(x, y),
            "md" => mul_div(x, y, d, round),
            "fm" => fixed_mul(x, y, round),
            "fd" => fixed_div(x, y, round),
            "bps" => bps(x, y, round),
            "pct" => percent(x, y, round),
            "scale" => rescale(x, y.try_into().unwrap(), d.try_into().unwrap(), round),
            "move" => {
                match transfer(x, y, d) {
                    Some((l, r)) => println!("{l},{r}"),
                    None => println!("Rejected"),
                }
                continue;
            }
            _ => panic!("unknown operation"),
        };
        println!("{}", encode(result));
    }
}
