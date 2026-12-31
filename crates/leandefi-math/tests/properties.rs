use leandefi_math::{mul_div, percent, rescale, Round};

#[test]
fn rounding_sandwich() {
    for a in 0..=64 {
        for b in 0..=64 {
            for d in 1..=37 {
                let lo = mul_div(a, b, d, Round::Down).unwrap();
                let hi = mul_div(a, b, d, Round::Up).unwrap();
                let n = a * b;
                assert!(lo * d <= n && n < (lo + 1) * d);
                assert!(n <= hi * d && hi * d < n + d);
                assert_eq!(lo == hi, n % d == 0);
            }
        }
    }
}

#[test]
fn scales_round_trip_and_rates_are_monotone() {
    for n in [0, 1, 15, 100, 1_000_000, 777_777_777] {
        for d in 0..=9 {
            let scaled = rescale(n, 0, d, Round::Down).unwrap();
            assert_eq!(rescale(scaled, d, 0, Round::Up), Ok(n));
        }
        for r in 0..100 {
            let a = percent(n, r, Round::Down).unwrap();
            let b = percent(n, r + 1, Round::Down).unwrap();
            assert!(a <= b && b <= n);
        }
    }
}
