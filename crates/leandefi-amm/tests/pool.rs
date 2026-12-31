use leandefi_amm::{Error, Pool, Side, CAP};

#[test]
fn reject_invalid_transitions() {
    assert_eq!(Pool::new(1, 9, 1), Err(Error::Invalid));
    assert_eq!(Pool::new(2, 0, 1), Err(Error::Invalid));
    assert_eq!(Pool::new(1_000, 100, 10_000), Err(Error::Invalid));
    let p = Pool::new(1_000, 100, 30).unwrap();
    assert_eq!(p.swap(Side::X, 1, 0), Err(Error::Dust));
    assert_eq!(p.swap(Side::X, CAP, 0), Err(Error::Capacity));
    assert_eq!(p.swap(Side::X, 20, 100), Err(Error::Slippage));
    assert_eq!(p.exact_out(Side::X, 100, CAP), Err(Error::Invalid));
    assert_eq!(p.withdraw(1_000), Err(Error::Insufficient));
    assert_eq!(p.deposit(100, 99, 100), Err(Error::Slippage));
    assert_eq!(p.state(), (1_000, 100, 1_000, 30));
}

#[test]
fn repeated_fills_and_proportional_liquidity() {
    let mut pool = Pool::new(100_000, 100_000, 30).unwrap();
    let (bigger, dx, dy) = pool.deposit(7_000, 7_000, 7_000).unwrap();
    assert_eq!((dx, dy), (7_000, 7_000));
    assert_eq!(bigger.withdraw(7_000), Ok((pool, dx, dy)));
    for n in 0..10_000_u64 {
        let side = if n % 2 == 0 { Side::X } else { Side::Y };
        let gross = 5 + n % 73;
        let fill = pool.swap(side, gross, 1).unwrap();
        let (x, y, s, _) = pool.state();
        let (a, b, t, _) = fill.pool.state();
        assert_eq!(s, t);
        assert!(a > 0 && b > 0 && a * b >= x * y);
        let (i, j, u, v) = match side {
            Side::X => (x, y, a, b),
            Side::Y => (y, x, b, a),
        };
        let fee = (gross * 30).div_ceil(10_000);
        let net = gross - fee;
        let reserve = (i * j).div_ceil(i + net);
        assert_eq!((u, v, fill.fee), (i + gross, reserve, fee));
        assert_eq!(v + fill.output, j);
        pool = fill.pool;
    }
}

#[test]
fn exact_output_is_minimal_across_fee_steps() {
    for fee in [0, 1, 30, 750, 9_999] {
        let p = Pool::new(217, 10_000, fee).unwrap();
        for out in 1..=150 {
            let fill = p.exact_out(Side::X, out, CAP).unwrap();
            let smaller = fill.input - 1;
            assert_eq!(fill.pool.state().1, 10_000 - out);
            assert!(p.quote(Side::X, fill.input).unwrap().output >= out);
            if let Ok(previous) = p.quote(Side::X, smaller) {
                assert!(previous.output < out);
            }
            assert_eq!(p.exact_out(Side::X, out, smaller), Err(Error::Slippage));
        }
    }
}

#[test]
fn full_width_quotes_match_the_complementary_reserve_formula() {
    let large = [2, 1 << 32, 1 << 63, CAP - 1, CAP];
    for x in large {
        for y in large {
            for fee in [0, 1, 30, 9_999] {
                let pool = Pool::new(x, y, fee).unwrap();
                for gross in [0, 1, 10_000, 1 << 32, CAP - x, CAP] {
                    let result = pool.quote(Side::X, gross);
                    if gross > CAP - x {
                        assert_eq!(result, Err(Error::Capacity));
                        continue;
                    }
                    let paid = (u128::from(gross) * u128::from(fee)).div_ceil(10_000);
                    let den = u128::from(x) + u128::from(gross) - paid;
                    let k = u128::from(x) * u128::from(y);
                    let reserve = k.div_ceil(den);
                    if reserve == u128::from(y) {
                        assert_eq!(result, Err(Error::Dust));
                        continue;
                    }
                    let fill = result.unwrap();
                    let (a, b, s, f) = fill.pool.state();
                    assert_eq!((a, s, f), (x + gross, x, fee));
                    assert_eq!((u128::from(b), u128::from(fill.fee)), (reserve, paid));
                    assert_eq!(b + fill.output, y);
                    assert!(u128::from(a) * u128::from(b) >= k);
                    assert_eq!(pool.swap(Side::X, gross, fill.output), Ok(fill));
                    let high = fill.output + 1;
                    assert_eq!(pool.swap(Side::X, gross, high), Err(Error::Slippage));
                }
            }
        }
    }
}
