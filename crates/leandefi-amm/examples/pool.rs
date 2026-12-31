use leandefi_amm::{Pool, Side};

fn main() {
    let mut p = Pool::new(100_000, 200_000, 30).unwrap();
    println!("side,input,fee,output,x,y,k");
    for (side, n) in [(Side::X, 1000), (Side::Y, 250), (Side::X, 320)] {
        let fill = p.swap(side, n, 1).unwrap();
        p = fill.pool;
        let (x, y, _, _) = p.state();
        let (fee, out) = (fill.fee, fill.output);
        let k = u128::from(x) * u128::from(y);
        println!("{side:?},{n},{fee},{out},{x},{y},{k}");
    }
}
