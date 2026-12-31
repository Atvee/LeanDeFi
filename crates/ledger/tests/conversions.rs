use ledger::{rescale, unsigned, Error, Round};

#[test]
fn signed_endpoints_and_one_past_max() {
    for x in [i128::MIN, -1] {
        assert_eq!(unsigned(x), Err(Error::Negative));
    }
    let m = i128::from(u64::MAX);
    assert_eq!(unsigned(0), Ok(0));
    assert_eq!(unsigned(m), Ok(u64::MAX));
    assert_eq!(unsigned(m + 1), Err(Error::Overflow));
    assert_eq!(unsigned(i128::MAX), Err(Error::Overflow));
}

#[test]
fn table_agrees_with_checked_exponentiation() {
    for places in u8::MIN..=u8::MAX {
        let expected = 10_u64
            .checked_pow(u32::from(places))
            .ok_or(Error::InvalidScale);
        for mode in [Round::Down, Round::Up] {
            assert_eq!(rescale(1, 0, places, mode), expected);
            let same = expected.map(|_| u64::MAX);
            assert_eq!(rescale(u64::MAX, places, places, mode), same);
            if let Ok(unit) = expected {
                assert_eq!(rescale(unit, places, 0, mode), Ok(1));
            } else {
                assert_eq!(rescale(0, places, 0, mode), Err(Error::InvalidScale));
            }
        }
    }
}
