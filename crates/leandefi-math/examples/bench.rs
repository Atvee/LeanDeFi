//! Single-threaded timing sample. Use repeated runs for statistical comparisons.
use leandefi_math::{mul_div, Round};
use std::hint::black_box;
use std::time::Instant;

fn main() {
    let count = 1_000_000_u64;
    let start = Instant::now();
    for n in 0..count {
        let q = mul_div(
            black_box(n),
            black_box(9997),
            black_box(10_000),
            Round::Down,
        );
        black_box(q.unwrap());
    }
    let ns = start.elapsed().as_nanos();
    println!("operation=mul_div_down calls={count} elapsed_ns={ns}");
}
