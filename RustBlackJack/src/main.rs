mod engine;
mod strategies;
mod tables;

use engine::{BET, simulate};
use std::str::FromStr;
use std::time::{Instant, SystemTime, UNIX_EPOCH};

fn usage() -> ! {
    eprintln!("Usage: rust_black_jack [rounds [seed]]");
    std::process::exit(1)
}

fn parse_unsigned_decimal<T: FromStr>(arg: String) -> T {
    if !arg.bytes().all(|byte| byte.is_ascii_digit()) {
        usage();
    }
    arg.parse().unwrap_or_else(|_| usage())
}

fn main() {
    let mut args = std::env::args().skip(1);
    let rounds: i32 = args.next().map_or(1_000_000, parse_unsigned_decimal);
    let seed = args.next().map_or_else(
        || {
            SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .unwrap()
                .as_secs() as u32
        },
        parse_unsigned_decimal,
    );
    if rounds <= 0 || args.next().is_some() {
        usage()
    }
    let start = Instant::now();
    let earnings = simulate(rounds, seed);
    let elapsed = start.elapsed();
    for (i, amount) in earnings.iter().enumerate() {
        let ret = *amount as f64 / (f64::from(rounds) * BET as f64) * 100.0;
        println!("Player {} earnings: {amount}\t\tReturn: {ret:.2}%", i + 1);
    }
    println!("Casino earnings: {}", -earnings.iter().sum::<i64>());
    println!(
        "Played {rounds} rounds in {:.3} seconds",
        elapsed.as_secs_f64()
    );
}
