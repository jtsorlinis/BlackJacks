use core::arch::aarch64::*;
use core::hint::{black_box, cold_path, select_unpredictable as select};
use core::mem::{transmute, zeroed};
use core::ptr::copy_nonoverlapping as copy;

pub const BET: i64 = 10;
const BET_UNIT: i64 = 5;
const STEP: u32 = 0x9e3779b9;
const CARDS: usize = 416;
const CUT: usize = 52;
const SEATS: usize = 5;
const DEALER: usize = 5;
const LANES: usize = 128;
const GROUPS: usize = LANES / 16;
const HALF: usize = 4;
const BLOCKS: usize = GROUPS / HALF;
const SHOE: usize = 448;
const GROUP_SHOES: usize = 16 * SHOE;
const READY: usize = 392;
const UNFINISHED: usize = CARDS + 4;
const REST: usize = CARDS + 5;
const BATCHES: usize = READY / 8;
const AHEAD: usize = 3;
const SHOE_ROUNDS: i64 = 31;
const SOFT: usize = 20;
const DOUBLED: usize = 40;
const SPLIT: usize = 80;
const HARD_BIAS: u8 = 84;
const SOFT_BIAS: u8 = 104;
const STATES: usize = 96;
const FINISHED: usize = 0x80;
const FINISHED_DOUBLED: usize = 0xa0;

type V = uint8x16_t;

macro_rules! n {
    ($x:expr) => {
        vdupq_n_u8($x)
    };
}

macro_rules! draw_one {
    ($states:ident, $state:ident, $at:ident) => {
        let drew = *$states.add($state * 16 + *$at as usize) as usize;
        let done = $state & FINISHED != 0;
        $at = $at.add(!done as usize);
        $state = select(done, $state, drew);
    };
}

macro_rules! k {
    ($x:expr) => {
        const { transmute::<[u8; 16], V>($x) }
    };
}

#[repr(C, align(128))]
struct Group {
    cards: [V; 15],
    hard: V,
    soft: V,
    splits: V,
    doubles: V,
    count: V,
    settled: V,
    bet: V,
    live: V,
    rounds: V,
    pos: [uint16x8_t; 2],
    last: [uint16x8_t; 2],
    result: [[V; 2]; SEATS + 1],
    todo: V,
    total: V,
    is_hard: V,
    split: V,
    extra_settled: V,
    extra_count: V,
    pad: [V; 18],
}

#[derive(Clone, Copy)]
#[repr(C)]
struct Extra {
    lane: u32,
    hand: u32,
    sum: i64,
}

struct Round {
    half: [u64; BLOCKS],
    played: u32,
}

#[repr(C, align(128))]
struct Align<T>(T);

static mut GROUP: [Group; GROUPS] = unsafe { zeroed() };
static mut SHOES: Align<[u8; LANES * SHOE + 64]> = Align([0; LANES * SHOE + 64]);
static mut DECKS: Align<[u8; 4 * SHOE]> = Align([0; 4 * SHOE]);
static mut EXTRA: Align<[Extra; LANES * 21]> = Align(
    [Extra {
        lane: 0,
        hand: 0,
        sum: 0,
    }; LANES * 21],
);
static mut TARGETS: Align<[u8; (BATCHES + AHEAD) * 64]> = Align([0; (BATCHES + AHEAD) * 64]);
static TWO: V = unsafe { transmute([2u8; 16]) };
static mut TOTALS: [i64; SEATS] = [0; SEATS];
static NEXT: Align<[u8; 11 * STATES * 16 + 4096]> = Align(build_next_states());
static FRESH: Align<[u8; CARDS]> = Align(fresh());

const P2: u8 = 1;
const P3: u8 = 2;
const P4: u8 = 4;
const P6: u8 = 8;
const P7: u8 = 16;
const P8: u8 = 32;
const P9: u8 = 64;
const PA: u8 = 128;
const H9: u8 = 1;
const H10: u8 = 2;
const H11: u8 = 4;
const S13: u8 = 8;
const S15: u8 = 16;
const S17: u8 = 32;
const S18: u8 = 64;

const HARD_LIMITS: [u8; 16] = [17, 17, 13, 13, 12, 12, 12, 17, 17, 17, 17, 0, 0, 0, 0, 0];
const SOFT_LIMITS: [u8; 16] = [7, 9, 8, 8, 8, 8, 8, 8, 8, 9, 9, 0, 0, 0, 0, 0];
const SPLIT_RANKS: [u8; 16] = [
    0,
    PA | P8,
    PA | P9 | P8 | P7 | P6 | P3 | P2,
    PA | P9 | P8 | P7 | P6 | P3 | P2,
    PA | P9 | P8 | P7 | P6 | P3 | P2,
    PA | P9 | P8 | P7 | P6 | P4 | P3 | P2,
    PA | P9 | P8 | P7 | P6 | P4 | P3 | P2,
    PA | P8 | P7 | P3 | P2,
    PA | P9 | P8,
    PA | P9 | P8,
    PA | P8,
    0,
    0,
    0,
    0,
    0,
];
const DOUBLE_HANDS: [u8; 16] = [
    0,
    0,
    H11 | H10,
    H11 | H10 | H9 | S18 | S17,
    H11 | H10 | H9 | S18 | S17 | S15,
    H11 | H10 | H9 | S18 | S17 | S15 | S13,
    H11 | H10 | H9 | S18 | S17 | S15 | S13,
    H11 | H10,
    H11 | H10,
    H11 | H10,
    H11,
    0,
    0,
    0,
    0,
    0,
];
const RANK_BITS: [u8; 16] = [0, PA, P2, P3, P4, 0, P6, P7, P8, P9, 0, 0, 0, 0, 0, 0];
const HILO: [u8; 16] = [0, 255, 1, 1, 1, 1, 1, 0, 0, 0, 255, 0, 0, 0, 0, 0];
const ACE11: [u8; 16] = [0, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
const LANE: [u8; 16] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15];
const BITS: [u8; 16] = [1, 2, 4, 8, 16, 32, 64, 128, 1, 2, 4, 8, 16, 32, 64, 128];
const HAND_BITS: [[u8; 16]; 2] = [
    [0, 0, 0, 0, 0, 0, 0, 0, 0, H9, H10, H11, 0, 0, 0, 0],
    [0, 0, 0, 0, 0, 0, 0, 0, 0, S13, S13, S15, S15, S17, S18, 0],
];

const fn fresh() -> [u8; CARDS] {
    let mut cards = [0; CARDS];
    let mut i = 0;
    while i < CARDS {
        cards[i] = if i % 13 < 9 { i % 13 + 1 } else { 10 } as u8;
        i += 1;
    }
    cards
}

const fn build_next_states() -> [u8; 11 * STATES * 16 + 4096] {
    let mut out = [0; 11 * STATES * 16 + 4096];
    let mut i = 0;
    while i < 11 * STATES * 16 {
        let (up, state, card) = (i / (STATES * 16), i / 16 % STATES, i % 16);
        let split = state >= SPLIT;
        let doubled = !split && state >= DOUBLED;
        let mut start = state
            - if split {
                SPLIT
            } else if doubled {
                DOUBLED
            } else {
                0
            };
        let has_ace = if split { start == 1 } else { start > SOFT };
        if !split && has_ace {
            start -= SOFT;
        }
        let total = start + card;
        let ace = (has_ace || card == 1) && total <= 11;
        let index = if ace { total + SOFT } else { total };
        let bit = if ace { index + 2 } else { index };
        let value = if total > 21 {
            0
        } else if ace {
            total + 10
        } else {
            total
        };
        let limit = if ace {
            SOFT_LIMITS[up]
        } else {
            HARD_LIMITS[up]
        } as usize;
        out[i] = if split && start == 0 {
            FINISHED
        } else if split && start == 1 {
            value | FINISHED
        } else if split && index < 30 && HAND_BITS[bit >> 4][bit & 15] & DOUBLE_HANDS[up] != 0 {
            index + DOUBLED
        } else if doubled {
            value + FINISHED_DOUBLED
        } else if total < limit {
            index
        } else {
            value | FINISHED
        } as u8;
        i += 1;
    }
    out
}

#[inline(always)]
unsafe fn lane<T>(v: *mut T, i: usize) -> *mut u8 {
    unsafe { v.cast::<u8>().add(i) }
}

#[inline(always)]
unsafe fn mix(mut r: uint32x4_t) -> int32x4_t {
    unsafe {
        r = veorq_u32(r, vshrq_n_u32::<16>(r));
        r = vmulq_u32(r, vdupq_n_u32(0x21f0aaad));
        r = veorq_u32(r, vshrq_n_u32::<15>(r));
        r = vmulq_u32(r, vdupq_n_u32(0x735a2d97));
        vreinterpretq_s32_u32(veor3q_u32(r, vshrq_n_u32::<15>(r), vdupq_n_u32(0x80000000)))
    }
}

const FIRST: uint32x4_t = unsafe {
    transmute([
        STEP,
        STEP.wrapping_mul(2),
        STEP.wrapping_mul(3),
        STEP.wrapping_mul(4),
    ])
};
const RANGE_LOW: int32x4_t = unsafe { transmute([416i32 << 15, 415 << 15, 414 << 15, 413 << 15]) };
const RANGE_HIGH: int32x4_t = unsafe { transmute([412i32 << 15, 411 << 15, 410 << 15, 409 << 15]) };

#[inline(always)]
unsafe fn target(
    to: *mut u8,
    t: uint32x4_t,
    step4: uint32x4_t,
    low: int32x4_t,
    high: int32x4_t,
) -> uint32x4_t {
    unsafe {
        let c = vaddq_u32(t, step4);
        let x = vqdmulhq_s32(mix(t), low);
        let y = vqdmulhq_s32(mix(c), high);
        vst1q_s16(to.cast(), vaddhn_high_s32(vaddhn_s32(x, low), y, high));
        vaddq_u32(c, step4)
    }
}

unsafe fn prime(seed: u32) {
    unsafe {
        let mut at = (&raw mut TARGETS).cast::<u8>().add(BATCHES * 64);
        let (mut low, mut high) = (RANGE_LOW, RANGE_HIGH);
        let mut t = [0u32, 1, 2, 3].map(|d| {
            vaddq_u32(
                FIRST,
                vdupq_n_u32(seed.wrapping_add(STEP.wrapping_mul(415 * d))),
            )
        });
        for _ in 0..AHEAD {
            for d in 0..4 {
                t[d] = target(
                    at.add(16 * d),
                    t[d],
                    vdupq_n_u32(STEP.wrapping_mul(4)),
                    low,
                    high,
                );
            }
            low = vsubq_s32(low, vdupq_n_s32(8 << 15));
            high = vsubq_s32(high, vdupq_n_s32(8 << 15));
            at = at.add(64);
        }
    }
}

#[allow(unused_assignments)]
#[inline(never)]
unsafe fn shuffle_four(
    s0: &mut [u8; SHOE],
    s1: &mut [u8; SHOE],
    s2: &mut [u8; SHOE],
    s3: &mut [u8; SHOE],
    seed: u32,
) {
    unsafe {
        let decks = (&raw mut DECKS).cast::<u8>();
        let (s0, s1, s2, s3) = (
            s0.as_mut_ptr(),
            s1.as_mut_ptr(),
            s2.as_mut_ptr(),
            s3.as_mut_ptr(),
        );
        let step4 = black_box(vdupq_n_u32(STEP.wrapping_mul(4)));
        let eight = black_box(vdupq_n_s32(8 << 15));
        macro_rules! start {
            ($s:ident, $d:literal) => {{
                let seed = seed.wrapping_add(STEP.wrapping_mul(415 * $d));
                $s.add(CARDS).cast::<u32>().write_unaligned(seed);
                *$s.add(UNFINISHED) = 1;
                vaddq_u32(
                    FIRST,
                    vdupq_n_u32(seed.wrapping_add(STEP.wrapping_mul(8 * AHEAD as u32))),
                )
            }};
        }
        let mut t0 = start!(s0, 0);
        let mut t1 = start!(s1, 1);
        let mut t2 = start!(s2, 2);
        let mut t3 = start!(s3, 3);
        let mut i = 0;
        while i < CARDS {
            let one = vld1q_u8(FRESH.0.as_ptr().add(i));
            let two = vld1q_u8(FRESH.0.as_ptr().add(i + 16));
            for d in 0..4 {
                vst1q_u8(decks.add(d * SHOE + i), one);
                vst1q_u8(decks.add(d * SHOE + i + 16), two);
            }
            i += 32;
        }
        let mut at = (&raw mut TARGETS).cast::<u8>();
        copy(at.add(BATCHES * 64), at, AHEAD * 64);
        let ahead = vdupq_n_s32((8 * AHEAD as i32) << 15);
        let (mut low, mut high) = (vsubq_s32(RANGE_LOW, ahead), vsubq_s32(RANGE_HIGH, ahead));
        let mut top = decks.add(CARDS - 1);
        macro_rules! swap {
            ($d:literal, $r:expr, $x:ident, $p:literal, $l:literal) => {
                let target = if $l == 3 {
                    $r >> 48
                } else {
                    $r >> (16 * $l) & 0xffff
                } as usize;
                let mine = *top.add($d * SHOE).sub($p);
                let slot = decks.add($d * SHOE).add(target);
                let theirs = u64::from(*slot);
                *slot = mine;
                $x = if $p == 0 {
                    theirs
                } else {
                    $x & !(255u64 << (8 * $p)) | theirs << (8 * $p)
                };
            };
        }
        let (m1, m2, top_bit) = (
            vdupq_n_u32(0x21f0aaad),
            vdupq_n_u32(0x735a2d97),
            vdupq_n_u32(0x80000000),
        );
        let mut out = 0;
        macro_rules! body {
            () => {{
                let (mut x0, mut x1, mut x2, mut x3) = (0u64, 0u64, 0u64, 0u64);
                let [r0, h0] = at.cast::<[u64; 2]>().read();
                let [r1, h1] = at.add(16).cast::<[u64; 2]>().read();
                let [r2, h2] = at.add(32).cast::<[u64; 2]>().read();
                let [r3, h3] = at.add(48).cast::<[u64; 2]>().read();
                let c = vaddq_u32(t0, step4);
                let p = vshrq_n_u32::<16>(t0);
                let q = vshrq_n_u32::<16>(c);
                let p = veorq_u32(t0, p);
                let q = veorq_u32(c, q);
                let p = vmulq_u32(p, m1);
                let q = vmulq_u32(q, m1);
                let ph = vshrq_n_u32::<15>(p);
                let qh = vshrq_n_u32::<15>(q);
                let p = veorq_u32(p, ph);
                swap!(0, r0, x0, 0, 0);
                let q = veorq_u32(q, qh);
                let p = vmulq_u32(p, m2);
                let q = vmulq_u32(q, m2);
                let ph = vshrq_n_u32::<15>(p);
                swap!(1, r1, x1, 0, 0);
                let qh = vshrq_n_u32::<15>(q);
                let p = vreinterpretq_s32_u32(veor3q_u32(p, ph, top_bit));
                swap!(2, r2, x2, 0, 0);
                let q = vreinterpretq_s32_u32(veor3q_u32(q, qh, top_bit));
                let p = vqdmulhq_s32(p, low);
                let q = vqdmulhq_s32(q, high);
                t0 = vaddq_u32(c, step4);
                swap!(3, r3, x3, 0, 0);
                let n = vaddhn_s32(p, low);
                let n0 = vaddhn_high_s32(n, q, high);
                swap!(0, r0, x0, 1, 1);
                let c = vaddq_u32(t1, step4);
                let p = vshrq_n_u32::<16>(t1);
                swap!(1, r1, x1, 1, 1);
                let q = vshrq_n_u32::<16>(c);
                let p = veorq_u32(t1, p);
                let q = veorq_u32(c, q);
                let p = vmulq_u32(p, m1);
                swap!(2, r2, x2, 1, 1);
                let q = vmulq_u32(q, m1);
                let ph = vshrq_n_u32::<15>(p);
                swap!(3, r3, x3, 1, 1);
                let qh = vshrq_n_u32::<15>(q);
                let p = veorq_u32(p, ph);
                let q = veorq_u32(q, qh);
                let p = vmulq_u32(p, m2);
                swap!(0, r0, x0, 2, 2);
                let q = vmulq_u32(q, m2);
                let ph = vshrq_n_u32::<15>(p);
                swap!(1, r1, x1, 2, 2);
                let qh = vshrq_n_u32::<15>(q);
                let p = vreinterpretq_s32_u32(veor3q_u32(p, ph, top_bit));
                let q = vreinterpretq_s32_u32(veor3q_u32(q, qh, top_bit));
                let p = vqdmulhq_s32(p, low);
                swap!(2, r2, x2, 2, 2);
                let q = vqdmulhq_s32(q, high);
                t1 = vaddq_u32(c, step4);
                swap!(3, r3, x3, 2, 2);
                let n = vaddhn_s32(p, low);
                let n1 = vaddhn_high_s32(n, q, high);
                vst1q_s16(at.add(AHEAD * 64 + 0).cast(), n0);
                vst1q_s16(at.add(AHEAD * 64 + 16).cast(), n1);
                swap!(0, r0, x0, 3, 3);
                let c = vaddq_u32(t2, step4);
                let p = vshrq_n_u32::<16>(t2);
                swap!(1, r1, x1, 3, 3);
                let q = vshrq_n_u32::<16>(c);
                let p = veorq_u32(t2, p);
                swap!(2, r2, x2, 3, 3);
                let q = veorq_u32(c, q);
                let p = vmulq_u32(p, m1);
                let q = vmulq_u32(q, m1);
                let ph = vshrq_n_u32::<15>(p);
                swap!(3, r3, x3, 3, 3);
                let qh = vshrq_n_u32::<15>(q);
                let p = veorq_u32(p, ph);
                swap!(0, h0, x0, 4, 0);
                let q = veorq_u32(q, qh);
                let p = vmulq_u32(p, m2);
                let q = vmulq_u32(q, m2);
                let ph = vshrq_n_u32::<15>(p);
                swap!(1, h1, x1, 4, 0);
                let qh = vshrq_n_u32::<15>(q);
                let p = vreinterpretq_s32_u32(veor3q_u32(p, ph, top_bit));
                swap!(2, h2, x2, 4, 0);
                let q = vreinterpretq_s32_u32(veor3q_u32(q, qh, top_bit));
                let p = vqdmulhq_s32(p, low);
                let q = vqdmulhq_s32(q, high);
                t2 = vaddq_u32(c, step4);
                swap!(3, h3, x3, 4, 0);
                let n = vaddhn_s32(p, low);
                let n2 = vaddhn_high_s32(n, q, high);
                swap!(0, h0, x0, 5, 1);
                let c = vaddq_u32(t3, step4);
                let p = vshrq_n_u32::<16>(t3);
                swap!(1, h1, x1, 5, 1);
                let q = vshrq_n_u32::<16>(c);
                let p = veorq_u32(t3, p);
                let q = veorq_u32(c, q);
                let p = vmulq_u32(p, m1);
                swap!(2, h2, x2, 5, 1);
                let q = vmulq_u32(q, m1);
                let ph = vshrq_n_u32::<15>(p);
                swap!(3, h3, x3, 5, 1);
                let qh = vshrq_n_u32::<15>(q);
                let p = veorq_u32(p, ph);
                let q = veorq_u32(q, qh);
                let p = vmulq_u32(p, m2);
                swap!(0, h0, x0, 6, 2);
                let q = vmulq_u32(q, m2);
                let ph = vshrq_n_u32::<15>(p);
                swap!(1, h1, x1, 6, 2);
                let qh = vshrq_n_u32::<15>(q);
                let p = vreinterpretq_s32_u32(veor3q_u32(p, ph, top_bit));
                let q = vreinterpretq_s32_u32(veor3q_u32(q, qh, top_bit));
                let p = vqdmulhq_s32(p, low);
                swap!(2, h2, x2, 6, 2);
                let q = vqdmulhq_s32(q, high);
                t3 = vaddq_u32(c, step4);
                swap!(3, h3, x3, 6, 2);
                let n = vaddhn_s32(p, low);
                let n3 = vaddhn_high_s32(n, q, high);
                vst1q_s16(at.add(AHEAD * 64 + 32).cast(), n2);
                vst1q_s16(at.add(AHEAD * 64 + 48).cast(), n3);
                swap!(0, h0, x0, 7, 3);
                swap!(1, h1, x1, 7, 3);
                swap!(2, h2, x2, 7, 3);
                swap!(3, h3, x3, 7, 3);
                low = vsubq_s32(low, eight);
                high = vsubq_s32(high, eight);
                at = at.add(64);
                top = top.sub(8);
                s0.add(out).cast::<u64>().write_unaligned(x0);
                s1.add(out).cast::<u64>().write_unaligned(x1);
                s2.add(out).cast::<u64>().write_unaligned(x2);
                s3.add(out).cast::<u64>().write_unaligned(x3);
                out += 8;
            }};
        }
        while out != READY - 8 * AHEAD {
            body!();
            body!();
        }
        let jump = vdupq_n_u32(STEP.wrapping_mul((4 * 415 - READY) as u32));
        t0 = vaddq_u32(t0, jump);
        t1 = vaddq_u32(t1, jump);
        t2 = vaddq_u32(t2, jump);
        t3 = vaddq_u32(t3, jump);
        (low, high) = (RANGE_LOW, RANGE_HIGH);
        body!();
        body!();
        body!();

        macro_rules! rest {
            ($s:ident, $d:literal) => {
                copy(decks.add($d * SHOE), $s.add(REST), CARDS - READY);
                $s.add(READY).write_bytes(0, 24);
            };
        }
        rest!(s0, 0);
        rest!(s1, 1);
        rest!(s2, 2);
        rest!(s3, 3);
    }
}

#[cold]
#[inline(never)]
unsafe fn finish_shuffle(shoe: *mut u8) {
    unsafe {
        let mut state = shoe.add(CARDS).cast::<u32>().read_unaligned();
        *shoe.add(UNFINISHED) = 0;
        state = state.wrapping_add(STEP.wrapping_mul(READY as u32));
        let mut rest = [0u8; CARDS - READY];
        copy(shoe.add(REST), rest.as_mut_ptr(), CARDS - READY);
        for left in (1..=CARDS - READY).rev() {
            state = state.wrapping_add(STEP);
            let mut r = state;
            r = (r ^ r >> 16).wrapping_mul(0x21f0aaad);
            r = (r ^ r >> 15).wrapping_mul(0x735a2d97);
            r ^= r >> 15;
            let at = (u64::from(r) * left as u64 >> 32) as usize;
            *shoe.add(CARDS - left) = rest[at];
            rest[at] = rest[left - 1];
        }
    }
}

#[inline(always)]
unsafe fn lane_mask(g: *const Group) -> u64 {
    unsafe {
        let bits = k!(BITS);
        let a = vpaddq_u8(vandq_u8((*g).todo, bits), vandq_u8((*g.add(1)).todo, bits));
        let b = vpaddq_u8(
            vandq_u8((*g.add(2)).todo, bits),
            vandq_u8((*g.add(3)).todo, bits),
        );
        let a = vpaddq_u8(a, b);
        vgetq_lane_u64::<0>(vreinterpretq_u64_u8(vpaddq_u8(a, a)))
    }
}

#[inline(always)]
unsafe fn bets(count: int8x8_t, pos: uint16x8_t, end: uint16x8_t) -> V {
    unsafe {
        let count = vmull_s8(count, vdup_n_s8(52));
        let left = vreinterpretq_s16_u16(vsubq_u16(end, pos));
        let trues = vcvtq_s16_f16(vdivq_f16(vcvtq_f16_s16(count), vcvtq_f16_s16(left)));
        let over = vmlsq_s16(count, trues, left);
        vreinterpretq_u8_s16(vsraq_n_s16::<15>(trues, over))
    }
}

#[inline(always)]
unsafe fn deal(g: &mut Group, shoes: *const u8) {
    unsafe {
        let held = vreinterpretq_s8_u8(g.count);
        let trues = vuzp1q_u8(
            bets(vget_low_s8(held), g.pos[0], g.last[0]),
            bets(vget_high_s8(held), g.pos[1], g.last[1]),
        );
        let bet = vmaxq_s8(vreinterpretq_s8_u8(vsubq_u8(trues, n!(1))), vdupq_n_s8(1));
        g.bet = vandq_u8(vreinterpretq_u8_s8(bet), g.live);

        let pos = (&raw const g.pos).cast::<u16>();
        let mut r = [n!(0); 16];
        let mut t = [n!(0); 16];
        for i in 0..16 {
            r[i] = vld1q_u8(shoes.add(*pos.add(i) as usize));
        }
        macro_rules! stage {
            ($to:ident, $from:ident) => {
                for i in 0..8 {
                    $to[2 * i] = vzip1q_u8($from[i], $from[i + 8]);
                    $to[2 * i + 1] = vzip2q_u8($from[i], $from[i + 8]);
                }
            };
        }
        stage!(t, r);
        stage!(r, t);
        stage!(t, r);
        stage!(r, t);
        for i in 0..15 {
            g.cards[i] = r[i];
        }
        let (up, hole) = (r[5], r[11]);
        let mut count = g.count;
        for i in 0..12 {
            count = vaddq_u8(count, vqtbl1q_u8(k!(HILO), r[i]));
        }
        g.count = count;
        let natural = vceqq_u8(
            vaddq_u8(up, hole),
            vqtbl1q_u8(k!(ACE11), vminq_u8(up, hole)),
        );
        let rule = vornq_u8(up, vbicq_u8(g.live, natural));
        g.hard = vqtbl1q_u8(k!(HARD_LIMITS), rule);
        g.soft = vqtbl1q_u8(k!(SOFT_LIMITS), rule);
        g.splits = vqtbl1q_u8(k!(SPLIT_RANKS), rule);
        g.doubles = vqtbl1q_u8(k!(DOUBLE_HANDS), rule);
        let used = vandq_u8(g.live, n!(12));
        g.pos[0] = vaddw_u8(g.pos[0], vget_low_u8(used));
        g.pos[1] = vaddw_high_u8(g.pos[1], used);
        g.settled = n!(255);
        g.extra_settled = n!(255);
        g.extra_count = n!(0);
    }
}

#[inline(always)]
unsafe fn draw_three<const GATHER: bool>(
    g: &mut Group,
    shoes: *const u8,
    mut total: V,
    mut drawing: V,
    hard: V,
    soft: V,
    mut eleven: V,
) -> (V, V, V) {
    unsafe {
        let card = if GATHER {
            let pos = (&raw const g.pos).cast::<u16>();
            macro_rules! four {
                ($i:literal) => {{
                    macro_rules! from {
                        ($j:literal) => {
                            shoes.add(*pos.add(4 * $i + $j) as usize).cast::<f32>()
                        };
                    }
                    let x = vsetq_lane_f32::<0>(from!(0).read_unaligned(), vdupq_n_f32(0.0));
                    let x = vsetq_lane_f32::<1>(from!(1).read_unaligned(), x);
                    let x = vsetq_lane_f32::<2>(from!(2).read_unaligned(), x);
                    vreinterpretq_u8_f32(vsetq_lane_f32::<3>(from!(3).read_unaligned(), x))
                }};
            }
            let (x0, x1, x2, x3) = (four!(0), four!(1), four!(2), four!(3));
            let (e0, e1) = (vuzp1q_u8(x0, x1), vuzp1q_u8(x2, x3));
            let (o0, o1) = (vuzp2q_u8(x0, x1), vuzp2q_u8(x2, x3));
            [vuzp1q_u8(e0, e1), vuzp1q_u8(o0, o1), vuzp2q_u8(e0, e1)]
        } else {
            [g.cards[12], g.cards[13], g.cards[14]]
        };
        let mut count = g.count;
        let mut draws = n!(0);
        let mut is_hard = n!(0);
        for card in card {
            draws = vaddq_u8(draws, drawing);
            let c = vandq_u8(card, drawing);
            total = vaddq_u8(total, c);
            eleven = vorrq_u8(eleven, vqtbl1q_u8(k!(ACE11), c));
            count = vaddq_u8(count, vqtbl1q_u8(k!(HILO), c));
            is_hard = vcgtq_u8(total, eleven);
            drawing = vcgtq_u8(vbslq_u8(is_hard, hard, soft), total);
        }
        let draws = vreinterpretq_s8_u8(draws);
        g.pos[0] = vreinterpretq_u16_s16(vsubw_s8(
            vreinterpretq_s16_u16(g.pos[0]),
            vget_low_s8(draws),
        ));
        g.pos[1] = vreinterpretq_u16_s16(vsubw_high_s8(vreinterpretq_s16_u16(g.pos[1]), draws));
        g.count = count;
        g.total = total;
        g.is_hard = is_hard;
        (total, is_hard, drawing)
    }
}

#[inline(never)]
unsafe fn play_seat<const SEAT: usize, const GATHER: bool>(half: usize) -> u64 {
    unsafe {
        let mut base = (&raw const SHOES)
            .cast::<u8>()
            .add(half * HALF * GROUP_SHOES);
        let half = (&raw mut GROUP).cast::<Group>().add(half * HALF);
        let two = (&raw const TWO).read_volatile();
        for i in 0..HALF {
            let g = &mut *half.add(i);
            let (first, second) = (g.cards[SEAT], g.cards[SEAT + SEATS + 1]);
            let total = vaddq_u8(first, second);
            let eleven = vqtbl1q_u8(k!(ACE11), vminq_u8(first, second));
            let is_hard = vcgtq_u8(total, eleven);
            let natural = vceqq_u8(total, eleven);
            let bit = vqtbl2q_u8(
                uint8x16x2_t(k!(HAND_BITS[0]), k!(HAND_BITS[1])),
                vmlaq_u8(total, eleven, two),
            );
            let doubled = vtstq_u8(g.doubles, bit);
            let pair = vandq_u8(vceqq_u8(first, second), first);
            let split = vtstq_u8(g.splits, vqtbl1q_u8(k!(RANK_BITS), pair));
            let special = vqaddq_u8(split, doubled);
            let (hard, soft) = (vqsubq_u8(g.hard, special), vqsubq_u8(g.soft, special));
            let drawing = vcgtq_u8(vbslq_u8(is_hard, g.hard, g.soft), total);
            let drawing = vorrq_u8(vbicq_u8(drawing, split), doubled);
            let (total, is_hard, drawing) =
                draw_three::<GATHER>(g, base, total, drawing, hard, soft, eleven);
            let todo = vorrq_u8(split, drawing);
            let bias = vbcaxq_u8(n!(HARD_BIAS), n!(HARD_BIAS ^ SOFT_BIAS), is_hard);
            let score = vsubq_u8(vmlaq_u8(bias, total, two), natural);
            let stake = vbslq_u8(doubled, n!(4), vsubq_u8(two, natural));
            g.todo = todo;
            g.split = split;
            g.result[SEAT] = [score, stake];
            g.settled = vandq_u8(g.settled, veor3q_u8(score, natural, todo));
            base = base.add(GROUP_SHOES);
        }
        lane_mask(half)
    }
}

#[inline(never)]
unsafe fn play_dealer(half: usize) -> u64 {
    unsafe {
        let mut base = (&raw const SHOES)
            .cast::<u8>()
            .add(half * HALF * GROUP_SHOES);
        let half = (&raw mut GROUP).cast::<Group>().add(half * HALF);
        let two = (&raw const TWO).read_volatile();
        for i in 0..HALF {
            let g = &mut *half.add(i);
            let (first, second) = (g.cards[DEALER], g.cards[DEALER + SEATS + 1]);
            let total = vaddq_u8(first, second);
            let eleven = vqtbl1q_u8(k!(ACE11), vminq_u8(first, second));
            let is_hard = vcgtq_u8(total, eleven);
            let natural = vceqq_u8(total, eleven);
            let settled = vreinterpretq_s8_u8(vandq_u8(g.settled, g.extra_settled));
            let wanted = vandq_u8(vcgezq_s8(settled), g.live);
            let (hard, soft) = (vandq_u8(wanted, n!(17)), vandq_u8(wanted, n!(7)));
            let drawing = vcgtq_u8(vbslq_u8(is_hard, hard, soft), total);
            let (total, is_hard, drawing) =
                draw_three::<true>(g, base, total, drawing, hard, soft, eleven);
            let bias = vbcaxq_u8(n!(HARD_BIAS), n!(HARD_BIAS ^ SOFT_BIAS), is_hard);
            let score = vreinterpretq_s8_u8(vmlaq_u8(bias, total, two));
            let score = vreinterpretq_u8_s8(vmaxq_s8(score, vdupq_n_s8(HARD_BIAS as i8 + 2)));
            g.result[DEALER][0] = vsubq_u8(score, natural);
            g.todo = drawing;
            base = base.add(GROUP_SHOES);
        }
        lane_mask(half)
    }
}

#[inline(always)]
unsafe fn count_cards(mut from: *const u8, mut left: isize) -> u8 {
    unsafe {
        let mut count = 0u8;
        loop {
            let c = vandq_u8(
                vqtbl1q_u8(k!(HILO), vld1q_u8(from)),
                vcgtq_u8(n!(if left > 16 { 16 } else { left } as u8), k!(LANE)),
            );
            count = count.wrapping_add(vaddvq_u8(c));
            from = from.add(16);
            left -= 16;
            if left <= 0 {
                return count;
            }
            cold_path();
        }
    }
}

#[cold]
#[inline(never)]
unsafe fn play_out(
    shoe: *mut u8,
    from: *const u8,
    states: *const u8,
    opening: *const u8,
    rank: usize,
    split: usize,
    limit: isize,
    mut extra: Extra,
    mut end: *mut Extra,
) -> (*const u8, usize, usize, *mut Extra) {
    unsafe {
        let before = end;
        loop {
            let mut at = from;
            let mut alive = 0;
            let mut pending = 1 + split;
            let mut splits = if rank == 32 { 0 } else { 2 };
            loop {
                let card = *at as usize;
                at = at.add(1);
                if card == rank && splits != 0 {
                    splits -= 1;
                    pending += 1;
                    continue;
                }
                let mut state = *opening.add(card) as usize;
                draw_one!(states, state, at);
                draw_one!(states, state, at);
                while state & FINISHED == 0 {
                    cold_path();
                    draw_one!(states, state, at);
                }
                alive |= state;
                pending -= 1;
                if pending == 0 {
                    if at.offset_from(shoe) > limit && *shoe.add(UNFINISHED) != 0 {
                        finish_shuffle(shoe);
                        end = before;
                        break;
                    }
                    return (at, state, alive, end);
                }
                extra.hand = state as u32;
                *end = extra;
                end = end.add(1);
            }
        }
    }
}

#[inline(never)]
unsafe fn finish_hands(half: usize, mut mask: u64, seat: usize, mut end: *mut Extra) -> *mut Extra {
    unsafe {
        let base0 = (&raw mut SHOES).cast::<u8>().add(half * HALF * GROUP_SHOES);
        let half = (&raw mut GROUP).cast::<Group>().add(half * HALF);
        let limit = (READY - 12 + 3 * seat) as isize;
        while mask != 0 {
            let bit = mask.trailing_zeros() as usize;
            let i = bit & 15;
            let g = half.add(bit >> 4);
            mask &= mask - 1;
            let shoe = base0.add(bit * SHOE);
            let base = shoe.sub(i * SHOE);
            let split = *lane(&raw mut (*g).split, i) as usize;
            let rank = *lane(&raw mut (*g).cards[seat], i) as usize & split;
            let soft = !*lane(&raw mut (*g).is_hard, i) as usize & SOFT;
            let start = select(
                split != 0,
                rank + SPLIT,
                *lane(&raw mut (*g).total, i) as usize + soft,
            );
            let split = split & 1;
            let states = NEXT
                .0
                .as_ptr()
                .add(*lane(&raw mut (*g).cards[DEALER], i) as usize * (STATES * 16));
            let pos = (&raw mut (*g).pos).cast::<u16>().add(i);
            let from = base.add(*pos as usize).cast_const();
            let opening = states.add(start * 16);
            let match_rank = select(rank < 2, 32, rank);
            let extra = Extra {
                lane: (g.byte_offset_from(&raw const GROUP) as usize + i) as u32,
                hand: 0,
                sum: 0,
            };

            let mut at = from.add(split).sub(1);
            let mut state = 0;
            let mut alive = 0;
            let mut next = end;
            let done = 'fast: {
                let first = *at as usize;
                if first == match_rank {
                    cold_path();
                    break 'fast false;
                }
                at = at.add(1);
                let mut state0 = *states.add((rank + SPLIT) * 16 + first) as usize;
                draw_one!(states, state0, at);
                draw_one!(states, state0, at);
                *end = Extra {
                    hand: state0 as u32,
                    ..extra
                };
                let second = *at as usize;
                if second == match_rank {
                    cold_path();
                    break 'fast false;
                }
                at = at.add(1);
                state = *opening.add(second) as usize;
                draw_one!(states, state, at);
                draw_one!(states, state, at);
                next = end.add(split);
                alive = state0 | state;
                (state0 & state & FINISHED != 0) & (at.offset_from(shoe) <= limit)
            };
            if !done {
                cold_path();
                (at, state, alive, next) = play_out(
                    shoe, from, states, opening, match_rank, split, limit, extra, end,
                );
            }
            end = next;
            *lane(&raw mut (*g).result[seat][0], i) = HARD_BIAS + 2 * (state & 31) as u8;
            *lane(&raw mut (*g).result[seat][1], i) = 2 + (state >> 4 & 2) as u8;
            let count = lane(&raw mut (*g).extra_count, i);
            *count = (*count).wrapping_add(count_cards(from, at.offset_from(from)));
            let settled = lane(&raw mut (*g).extra_settled, i);
            *settled = select(alive & 31 != 0, 0, *settled);
            *pos = at.offset_from(base) as u16;
        }
        end
    }
}

#[inline(never)]
unsafe fn finish_dealer(half: usize, mut mask: u64) {
    unsafe {
        let base0 = (&raw mut SHOES).cast::<u8>().add(half * HALF * GROUP_SHOES);
        let half = (&raw mut GROUP).cast::<Group>().add(half * HALF);
        let states = NEXT.0.as_ptr();
        while mask != 0 {
            let bit = mask.trailing_zeros() as usize;
            let i = bit & 15;
            let g = half.add(bit >> 4);
            mask &= mask - 1;
            let shoe = base0.add(bit * SHOE);
            let base = shoe.sub(i * SHOE);
            let start = *lane(&raw mut (*g).total, i) as usize
                + (!*lane(&raw mut (*g).is_hard, i) as usize & SOFT);
            let pos = (&raw mut (*g).pos).cast::<u16>().add(i);
            let mut from = base.add(*pos as usize).cast_const();
            if from.offset_from(shoe) > READY as isize {
                cold_path();
                if *shoe.add(UNFINISHED) != 0 {
                    finish_shuffle(shoe);
                    from = shoe.add(READY);
                }
            }
            let mut at;
            let mut state;
            loop {
                at = from;
                state = start;
                draw_one!(states, state, at);
                draw_one!(states, state, at);
                draw_one!(states, state, at);
                while state & FINISHED == 0 {
                    cold_path();
                    draw_one!(states, state, at);
                }
                if at.offset_from(shoe) > READY as isize {
                    cold_path();
                    if *shoe.add(UNFINISHED) != 0 {
                        finish_shuffle(shoe);
                        continue;
                    }
                }
                break;
            }
            let score = state & 31;
            *lane(&raw mut (*g).result[DEALER][0], i) =
                (HARD_BIAS as usize + 2 * score.max(1)) as u8;
            let count = lane(&raw mut (*g).extra_count, i);
            *count = (*count).wrapping_add(count_cards(from, at.offset_from(from)));
            *pos = at.offset_from(base) as u16;
        }
    }
}

#[inline(never)]
unsafe fn play_round() -> Round {
    unsafe {
        let groups = (&raw mut GROUP).cast::<Group>();
        let shoes = (&raw const SHOES).cast::<u8>();
        for i in 0..GROUPS {
            deal(&mut *groups.add(i), shoes.add(i * GROUP_SHOES));
        }
        let extra = (&raw mut EXTRA).cast::<Extra>();
        let mut end = extra.add(1);
        let mut ends = [extra; SEATS + 1];
        let mut m0 = play_seat::<0, false>(0);
        let mut m1 = play_seat::<0, false>(1);
        macro_rules! turn {
            ($n:literal, $next:expr) => {
                end = finish_hands(0, m0, $n, end);
                m0 = $next(0);
                end = finish_hands(1, m1, $n, end);
                ends[$n + 1] = end.sub(1);
                m1 = $next(1);
            };
        }
        turn!(0, play_seat::<1, true>);
        turn!(1, play_seat::<2, true>);
        turn!(2, play_seat::<3, true>);
        turn!(3, play_seat::<4, true>);
        turn!(4, play_dealer);
        finish_dealer(0, m0);
        finish_dealer(1, m1);

        let mut won = [vdupq_n_s32(0); SEATS];
        let mut played = n!(0);
        for i in 0..GROUPS {
            let g = &mut *groups.add(i);
            let dealer = vreinterpretq_s8_u8(g.result[DEALER][0]);
            let bet = vreinterpretq_s8_u8(g.bet);
            for i in 0..SEATS {
                let score = vreinterpretq_s8_u8(g.result[i][0]);
                let sign = vsubq_u8(vcgtq_s8(dealer, score), vcgtq_s8(score, dealer));
                won[i] = vdotq_s32(
                    won[i],
                    bet,
                    vreinterpretq_s8_u8(vmulq_u8(sign, g.result[i][1])),
                );
            }
            let live = g.live;
            g.count = vaddq_u8(g.count, g.extra_count);
            let open = vcombine_u8(
                vqshrn_n_u16::<1>(vqsubq_u16(g.last[0], g.pos[0])),
                vqshrn_n_u16::<1>(vqsubq_u16(g.last[1], g.pos[1])),
            );
            let open = vcgeq_u8(open, n!(CUT as u8 / 2));
            let rounds = vaddq_u8(g.rounds, live);
            let open = vandq_u8(vandq_u8(open, vtstq_u8(rounds, rounds)), live);
            played = vsubq_u8(played, live);
            g.live = open;
            g.rounds = rounds;
            g.todo = vbicq_u8(live, open);
        }
        let result = Round {
            played: u32::from(vaddlvq_u8(played)),
            half: [lane_mask(groups), lane_mask(groups.add(HALF))],
        };
        let totals = &mut *(&raw mut TOTALS);
        for i in 0..SEATS {
            totals[i] += vaddlvq_s32(won[i]);
        }
        let mut e = extra.add(1);
        let mut sum = 0;
        while e < end {
            let Extra { lane: i, hand, .. } = *e;
            let i = i as usize;
            let score = u32::from(HARD_BIAS) + 2 * (hand & 31);
            let dealer = u32::from(*lane(&raw mut (*groups).result[DEALER][0], i));
            let win = i64::from(*lane(&raw mut (*groups).bet, i)) << (hand >> 5 & 1);
            let win = select(score == dealer, 0, win);
            sum += select(score < dealer, -win, win);
            (*e).sum = sum;
            e = e.add(1);
        }
        for i in 0..SEATS {
            totals[i] += 2 * ((*ends[i + 1]).sum - (*ends[i]).sum);
        }
        result
    }
}

unsafe fn start_four(lanes: [u8; 4], seed: &mut u32) {
    unsafe {
        let shoes = (&raw mut SHOES).cast::<u8>();
        let shoe = lanes.map(|at| {
            let at = at as usize;
            let g = (&raw mut GROUP).cast::<Group>().add(at >> 4);
            let i = at & 15;
            *(&raw mut (*g).pos).cast::<u16>().add(i) = (i * SHOE) as u16;
            *lane(&raw mut (*g).count, i) = 0;
            *lane(&raw mut (*g).live, i) = 255;
            *lane(&raw mut (*g).rounds, i) = 255;
            shoes.add(at * SHOE).cast::<[u8; SHOE]>()
        });
        shuffle_four(
            &mut *shoe[0],
            &mut *shoe[1],
            &mut *shoe[2],
            &mut *shoe[3],
            *seed,
        );
        *seed = seed.wrapping_add(STEP.wrapping_mul(4 * 415));
    }
}

#[inline(never)]
unsafe fn fill(seed: &mut u32) {
    for i in (0..LANES as u8).step_by(4) {
        unsafe { start_four([i, i + 1, i + 2, i + 3], seed) };
    }
}

pub fn simulate(rounds: i32, mut seed: u32) -> [i64; SEATS] {
    unsafe {
        let rounds = i64::from(rounds);
        let groups = (&raw mut GROUP).cast::<Group>();
        for i in 0..LANES {
            *(&raw mut (*groups.add(i >> 4)).last)
                .cast::<u16>()
                .add(i & 15) = ((i & 15) * SHOE + CARDS) as u16;
        }
        let interval = if rounds > 1000 { rounds / 100 } else { 0 };
        let mut next = interval;
        let mut played = 0;
        macro_rules! progress {
            () => {
                while interval != 0 && next <= played {
                    crate::print(2, format_args!("\tProgress: {}%\r", next * 100 / rounds));
                    next += interval;
                }
            };
        }
        prime(seed);
        let lanes = LANES as i64;
        if rounds >= 2 * lanes * SHOE_ROUNDS {
            let (mut low, mut high) = (0u64, 0u64);
            fill(&mut seed);
            loop {
                let r = play_round();
                if r.played == 0 {
                    break;
                }
                played += i64::from(r.played);
                progress!();
                if played + lanes * SHOE_ROUNDS > rounds {
                    continue;
                }
                low |= r.half[0];
                high |= r.half[1];
                let mut count = low.count_ones() + high.count_ones();
                while count >= 4 {
                    let next = [0; 4].map(|_: u8| {
                        let empty = low == 0;
                        let lane = select(empty, high, low).trailing_zeros() as u8;
                        high = select(empty, high & high.wrapping_sub(1), high);
                        low &= low.wrapping_sub(1);
                        lane + (u8::from(empty) << 6)
                    });
                    start_four(next, &mut seed);
                    count -= 4;
                }
            }
        }
        while played < rounds {
            let saved = TOTALS;
            let mut batch = 0;
            fill(&mut seed);
            loop {
                let n = play_round().played;
                if n == 0 {
                    break;
                }
                batch += i64::from(n);
            }
            if batch > rounds - played {
                batch = rounds - played;
                TOTALS = saved;
                let mut left = batch;
                for i in 0..LANES {
                    let g = groups.add(i >> 4);
                    let i = i & 15;
                    let limit = left.min(255 - i64::from(*lane(&raw mut (*g).rounds, i)));
                    left -= limit;
                    *lane(&raw mut (*g).rounds, i) = limit as u8;
                    *lane(&raw mut (*g).live, i) = if limit != 0 { 255 } else { 0 };
                    *lane(&raw mut (*g).count, i) = 0;
                    *(&raw mut (*g).pos).cast::<u16>().add(i) = (i * SHOE) as u16;
                }
                while play_round().played != 0 {}
            }
            played += batch;
            progress!();
        }
        let totals = TOTALS;
        totals.map(|total| total * BET_UNIT)
    }
}
