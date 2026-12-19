mod engine;
mod strategies;

use engine::{BET, simulate};
use mimalloc::MiMalloc;
use std::time::{Instant, SystemTime, UNIX_EPOCH};

#[global_allocator]
static GLOBAL: MiMalloc = MiMalloc;

fn usage() -> ! {
    eprintln!("Usage: rust_black_jack [rounds [seed]]");
    std::process::exit(1)
}

fn main() {
    let mut args = std::env::args().skip(1);
    let rounds: i32 = args
        .next()
        .map_or(1000000, |s| s.parse().unwrap_or_else(|_| usage()));
    let seed = args.next().map_or_else(
        || {
            SystemTime::now()
                .duration_since(UNIX_EPOCH)
                .unwrap()
                .as_secs()
        },
        |s| s.parse().unwrap_or_else(|_| usage()),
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
