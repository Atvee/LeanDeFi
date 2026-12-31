use leandefi_amm::{Error, Pool, Side};

// The test trace stays below 2^32 per field, so four factors fit exactly.
// The Lean history proof cross-multiplies in unbounded naturals.
fn product(x: u64, y: u64, s: u64) -> u128 {
    for v in [x, y, s] {
        assert!(u32::try_from(v).is_ok());
    }
    u128::from(x) * u128::from(y) * u128::from(s).pow(2)
}

fn main() {
    let mut pool = Pool::new(100_003, 200_003, 37).unwrap();
    let mut seed = 0x5a17_f00d_4626_0001_u64;
    let mut decreases = 0;
    println!("step,x,y,supply,fee");
    for step in 0..4096 {
        seed ^= seed << 13;
        seed ^= seed >> 7;
        seed ^= seed << 17;
        let n = 11 + seed % 89;
        let side = if seed & 1 == 0 { Side::X } else { Side::Y };
        let (x, y, s, fee) = pool.state();
        pool = match step % 4 {
            0 => {
                let (next, dx, dy) = pool.deposit(n, 500, 500).unwrap();
                assert_eq!(next.state(), (x + dx, y + dy, s + n, fee));
                next
            }
            2 => {
                let (next, dx, dy) = pool.withdraw(n).unwrap();
                assert_eq!(next.state(), (x - dx, y - dy, s - n, fee));
                next
            }
            _ => {
                let fill = if step % 4 == 1 {
                    pool.swap(side, n, 1).unwrap()
                } else {
                    pool.exact_out(side, n, 500).unwrap()
                };
                let (a, b) = match side {
                    Side::X => (x + fill.input, y - fill.output),
                    Side::Y => (x - fill.output, y + fill.input),
                };
                assert_eq!(fill.pool.state(), (a, b, s, fee));
                fill.pool
            }
        };
        let (a, b, t, rate) = pool.state();
        assert!(a > 0 && b > 0 && t > 0);
        if product(a, b, 1) < product(x, y, 1) {
            decreases += 1;
        }
        println!("{step},{a},{b},{t},{rate}");
        assert!(product(a, b, s) >= product(x, y, t));
    }
    assert_eq!(decreases, 1024);
    let state = pool.state();
    assert_eq!(pool.withdraw(state.2), Err(Error::Insufficient));
    assert_eq!(pool.state(), state);
}
