#![no_std]
#![no_main]

mod engine;

use core::ffi::{CStr, c_char, c_int};
use core::fmt::{Arguments, Error, Result, Write};
use core::panic::PanicInfo;
use core::str::FromStr;
use engine::{BET, simulate};

#[repr(C)]
#[derive(Default)]
struct Time {
    seconds: i64,
    nanoseconds: i64,
}

#[link(name = "System")]
unsafe extern "C" {
    safe fn exit(status: c_int) -> !;
    safe fn clock_gettime(clock: c_int, time: &mut Time) -> c_int;
    fn write(fd: c_int, bytes: *const u8, count: usize) -> isize;
}

const REALTIME: c_int = 0;
const MONOTONIC: c_int = 6;

struct Text {
    bytes: [u8; 512],
    len: usize,
}

impl Write for Text {
    fn write_str(&mut self, text: &str) -> Result {
        let end = self.len + text.len();
        let to = self.bytes.get_mut(self.len..end).ok_or(Error)?;
        to.copy_from_slice(text.as_bytes());
        self.len = end;
        Ok(())
    }
}

fn print(fd: c_int, args: Arguments) {
    let mut text = Text {
        bytes: [0; 512],
        len: 0,
    };
    _ = text.write_fmt(args);
    unsafe { write(fd, text.bytes.as_ptr(), text.len) };
}

#[panic_handler]
fn panic(_: &PanicInfo) -> ! {
    exit(101)
}

#[cfg(debug_assertions)]
#[unsafe(no_mangle)]
extern "C" fn rust_eh_personality() {}

fn usage() -> ! {
    print(2, format_args!("Usage: rust_black_jack [rounds [seed]]\n"));
    exit(1)
}

fn now(clock: c_int) -> Time {
    let mut time = Time::default();
    clock_gettime(clock, &mut time);
    time
}

fn parse_unsigned_decimal<T: FromStr>(arg: &CStr) -> T {
    let Ok(arg) = arg.to_str() else { usage() };
    if !arg.bytes().all(|byte| byte.is_ascii_digit()) {
        usage();
    }
    arg.parse().unwrap_or_else(|_| usage())
}

#[unsafe(no_mangle)]
extern "C" fn main(argc: c_int, argv: *const *const c_char) -> c_int {
    let arg = |i: c_int| (i < argc).then(|| unsafe { CStr::from_ptr(*argv.add(i as usize)) });
    let rounds: i32 = arg(1).map_or(1_000_000, parse_unsigned_decimal);
    let seed = arg(2).map_or_else(|| now(REALTIME).seconds as u32, parse_unsigned_decimal);
    if rounds <= 0 || argc > 3 {
        usage()
    }
    let start = now(MONOTONIC);
    let earnings = simulate(rounds, seed);
    let end = now(MONOTONIC);
    let elapsed =
        (end.seconds - start.seconds) as f64 + (end.nanoseconds - start.nanoseconds) as f64 / 1e9;
    let stake = f64::from(rounds) * BET as f64;
    let [a, b, c, d, e] = earnings;
    let [v, w, x, y, z] = earnings.map(|amount| amount as f64 / stake * 100.0);
    print(
        1,
        format_args!(
            "Player 1 earnings: {a}\t\tReturn: {v:.2}%\n\
             Player 2 earnings: {b}\t\tReturn: {w:.2}%\n\
             Player 3 earnings: {c}\t\tReturn: {x:.2}%\n\
             Player 4 earnings: {d}\t\tReturn: {y:.2}%\n\
             Player 5 earnings: {e}\t\tReturn: {z:.2}%\n\
             Casino earnings: {}\n\
             Played {rounds} rounds in {elapsed:.3} seconds\n",
            -(a + b + c + d + e)
        ),
    );
    0
}
