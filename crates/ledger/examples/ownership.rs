//! Replay synthetic account requests. Emit the complete selected book after each row.
use ledger::positions::*;
use ledger::{Action, Order, Side};
use std::io::{self, BufRead};

fn main() {
    let mut pool = open_pool::<8>(10_000, 20_000, 37, 3).unwrap();
    let mut vault = open_vault::<8>();
    for line in io::stdin().lock().lines() {
        let row = line.unwrap();
        let mut f = row.split_whitespace();
        let op = f.next().unwrap();
        let who = f.next().unwrap().parse::<usize>().unwrap();
        let n = f.next().unwrap().parse::<u64>().unwrap();
        let lim = f.next().unwrap().parse::<u64>().unwrap();
        let side = if who % 2 == 0 { Side::X } else { Side::Y };
        let saved = vault;
        let outcome = match op {
            "exit" | "probe" => redeem_all(vault, who).map(|(b, x, y)| {
                vault = b;
                (x, y, 0)
            }),
            "lp_send" => {
                let dst = usize::try_from(lim).unwrap();
                transfer_shares(pool, who, dst, n).map(|b| {
                    pool = b;
                    (n, 0, 0)
                })
            }
            "vault_send" => {
                let dst = usize::try_from(lim).unwrap();
                transfer_shares(vault, who, dst, n).map(|b| {
                    vault = b;
                    (n, 0, 0)
                })
            }
            "provide" | "remove" => {
                let result = if op == "provide" {
                    provide(pool, who, n, lim, lim)
                } else {
                    remove(pool, who, n)
                };
                result.map(|(b, x, y)| {
                    pool = b;
                    (x, y, 0)
                })
            }
            "in" | "out" => {
                let order = if op == "in" {
                    Order::Input(n, lim)
                } else {
                    Order::Output(n, lim)
                };
                exchange(pool, side, order).map(|(b, g, o, fee)| {
                    pool = b;
                    (g, o, fee)
                })
            }
            "donate" => donate(vault, n).map(|b| {
                vault = b;
                (n, 0, 0)
            }),
            _ => {
                let a = match op {
                    "deposit" => Action::Deposit(n),
                    "mint" => Action::Mint(n),
                    "withdraw" => Action::Withdraw(n),
                    "redeem" => Action::Redeem(n),
                    _ => panic!("bad request"),
                };
                transact(vault, who, a).map(|(b, x, y)| {
                    vault = b;
                    (x, y, 0)
                })
            }
        };
        match outcome {
            Ok((x, y, fee)) => print!("Ok,{x},{y},{fee}"),
            Err(e) => print!("{e:?},0,0,0"),
        }
        let (p, lp) = snapshot(pool);
        let (v, vs) = snapshot(vault);
        let (x, y, s, fee) = p.state();
        let (a, t) = v.totals();
        print!(",{x},{y},{s},{fee},{a},{t}");
        for bal in lp.into_iter().chain(vs) {
            print!(",{bal}");
        }
        println!();
        if op == "probe" {
            vault = saved;
        }
    }
}
