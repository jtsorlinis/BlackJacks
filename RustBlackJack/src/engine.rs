use crate::strategies::{MAP_HARD, MAP_SOFT, MAP_SPLIT};

pub const BET: i64 = 10;
const PLAYERS: usize = 5;
const MAX_HANDS: usize = 4;
const CARDS: usize = 52 * 8;
const CUT: usize = 52;

#[derive(Clone, Copy)]
#[repr(u8)]
enum Rank {
    Two = 2,
    Three,
    Four,
    Five,
    Six,
    Seven,
    Eight,
    Nine,
    Ten,
    Ace,
}

const ACE: usize = Rank::Ace as usize;
const RANKS: usize = ACE + 1;
const HI_LO: [i8; RANKS] = [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1];

// Terminal scores, then split, hit and double-down states.
// Each drawing state holds the total and an offset for a soft ace.
const BUST: usize = 0;
const NATURAL: usize = 1;
const TOTALS: usize = 22;
const DOUBLED: usize = TOTALS;
const SPLIT: usize = 2 * TOTALS;
const HIT: usize = SPLIT + 1;
const DOUBLE_DOWN: usize = HIT + 2 * TOTALS;
const STATES: usize = DOUBLE_DOWN + 2 * TOTALS;

#[derive(Clone, Copy, Default)]
struct Step {
    state: u8,
    count: i8,
}

// Pad each row to a power of two for cheap indexing by state and card.
type Row = [Step; 16];

// A step stores its state in a byte. Reserve a row for every possible value
// so indexing by step.state needs no extra range check.
const DRAW_ROWS: usize = u8::MAX as usize + 1;

struct Strategy {
    open: [Row; RANKS],
    draw: [Row; DRAW_ROWS],
    no_split: [usize; RANKS],
}

// Evaluate both cheap comparisons so a bust doesn't introduce a branch.
fn needs_dealer(score: usize) -> bool {
    (score > NATURAL) & (score != DOUBLED)
}

fn add_card(mut total: usize, mut soft: bool, mut card: usize) -> (usize, bool) {
    if card == ACE && (soft || total >= 11) {
        card = 1;
    }
    soft |= card == ACE;
    total += card;
    if total > 21 && soft {
        (total - 10, false)
    } else {
        (total, soft)
    }
}

fn decide(up: usize, total: usize, soft: bool, initial: bool, pair: usize) -> usize {
    if total > 21 {
        return BUST;
    }
    let hand = total + TOTALS * usize::from(soft);
    if up == 0 {
        return if total >= 17 { total } else { HIT + hand };
    }
    if total == 21 {
        return if initial { NATURAL } else { 21 };
    }
    let action = match pair {
        0 | 5 | 10 => {
            if soft {
                MAP_SOFT[total * RANKS + up]
            } else {
                MAP_HARD[total * RANKS + up]
            }
        }
        _ => MAP_SPLIT[pair * RANKS + up],
    };
    match action {
        'P' => SPLIT,
        'S' => total,
        'D' if initial => DOUBLE_DOWN + hand,
        'D' if soft && total == 18 => 18,
        _ => HIT + hand,
    }
}

impl Strategy {
    fn new(up: usize) -> Self {
        let mut s = Self {
            open: [Row::default(); RANKS],
            draw: [Row::default(); DRAW_ROWS],
            no_split: [0; RANKS],
        };
        for a in 2..=ACE {
            for b in 2..=ACE {
                let (total, soft) = add_card(a, a == ACE, b);
                let state = decide(up, total, soft, true, if a == b { a } else { 0 });
                s.open[a][b] = Step {
                    state: state as u8,
                    count: HI_LO[a] + HI_LO[b],
                };
                if state == SPLIT && a != ACE {
                    s.no_split[a] = decide(up, total, soft, true, 0);
                }
            }
        }
        for (state, row) in s.draw[..STATES].iter_mut().enumerate() {
            for card in 2..=ACE {
                if state < HIT {
                    row[card] = Step {
                        state: state as u8,
                        count: 0,
                    };
                    continue;
                }
                let hand = (state - HIT) % (2 * TOTALS);
                let (total, soft) = add_card(hand % TOTALS, hand >= TOTALS, card);
                let next = if state >= DOUBLE_DOWN {
                    DOUBLED + if total > 21 { BUST } else { total }
                } else {
                    decide(up, total, soft, false, 0)
                };
                row[card] = Step {
                    state: next as u8,
                    count: HI_LO[card],
                };
            }
        }
        s
    }
}

struct Tables {
    strategy: [Strategy; RANKS],
    payout: [[i64; SPLIT]; TOTALS],
}

impl Tables {
    fn new() -> Self {
        let strategy = std::array::from_fn(Strategy::new);
        let payout = std::array::from_fn(|dealer| {
            std::array::from_fn(|score| {
                let total = score % TOTALS;
                let stake = if score >= DOUBLED { 4 } else { 2 };
                if score == NATURAL {
                    3
                } else if total == BUST || total < dealer {
                    -stake
                } else if total > dealer {
                    stake
                } else {
                    0
                }
            })
        });
        Self { strategy, payout }
    }
}

struct Shoe {
    cards: [Rank; CARDS + 1],
    used: usize,
    count: i32,
}

// Wyrand with multiply-high range reduction.
#[inline]
fn sample(seed: &mut u64, n: u64) -> u128 {
    *seed = seed.wrapping_add(0xa0761d6478bd642f);
    let product = u128::from(*seed) * u128::from(*seed ^ 0xe7037ed1a0b428db);
    let random = (product >> 64) as u64 ^ product as u64;
    u128::from(random) * u128::from(n)
}

impl Shoe {
    fn shuffle(&mut self, seed: &mut u64) {
        for i in 0..CARDS - 1 {
            let n = (CARDS - i) as u64;
            let mut scaled = sample(seed, n);
            // Only the small biased tail needs a division or another sample.
            if (scaled as u64) < n {
                let threshold = n.wrapping_neg() % n;
                while (scaled as u64) < threshold {
                    scaled = sample(seed, n);
                }
            }
            let j = CARDS - 1 - (scaled >> 64) as usize;
            self.cards.swap(i, j);
        }
    }

    #[inline]
    fn take(&mut self) -> usize {
        assert!(self.used < CARDS, "shoe exhausted");
        let card = self.cards[self.used];
        self.used += 1;
        card as usize
    }

    #[inline]
    fn finish(&mut self, s: &Strategy, mut state: usize) -> usize {
        while state >= HIT {
            let next = s.draw[state][self.take()];
            self.count += i32::from(next.count);
            state = next.state as usize;
        }
        state
    }

    #[inline(never)]
    fn split(
        &mut self,
        s: &Strategy,
        rank: usize,
        seat: usize,
        extras: &mut Vec<(usize, usize)>,
    ) -> usize {
        let mut hands = 2;
        let mut finished = 0;
        let mut first = 0;
        while finished < hands {
            let card = self.take();
            self.count += i32::from(HI_LO[card]);
            let mut state = s.open[rank][card].state as usize;
            if rank == ACE {
                state = if card == ACE { 12 } else { ACE + card };
            } else if state == SPLIT {
                if hands < MAX_HANDS {
                    hands += 1;
                    continue;
                }
                state = s.no_split[rank];
            }
            let score = self.finish(s, state);
            if finished == 0 {
                first = score;
            } else {
                extras.push((seat, score));
            }
            finished += 1;
        }
        first
    }

    #[inline(always)]
    fn round(
        &mut self,
        t: &Tables,
        earnings: &mut [i64; PLAYERS],
        extras: &mut Vec<(usize, usize)>,
    ) {
        let true_count = self.count * 52 / (CARDS - self.used) as i32;
        let half_bet = BET / 2 * i64::from((true_count - 1).max(1));
        let start = self.used;
        self.used += 2 * (PLAYERS + 1);
        let up = self.cards[start + PLAYERS] as usize;
        let dealer = &t.strategy[0];
        let s = &t.strategy[up];
        let house = dealer.open[up][self.cards[self.used - 1] as usize];
        self.count += i32::from(house.count);
        if house.state == 21 {
            for (i, balance) in earnings.iter_mut().enumerate() {
                let open = s.open[self.cards[start + i] as usize]
                    [self.cards[start + i + PLAYERS + 1] as usize];
                self.count += i32::from(open.count);
                if open.state as usize != NATURAL {
                    *balance -= 2 * half_bet;
                }
            }
            return;
        }
        let mut scores = [0; PLAYERS];
        let mut active = false;
        extras.clear();
        for (i, score) in scores.iter_mut().enumerate() {
            let rank = self.cards[start + i] as usize;
            let open = s.open[rank][self.cards[start + i + PLAYERS + 1] as usize];
            // A standing hand peeks at the next card without consuming it.
            let next = s.draw[open.state as usize][self.cards[self.used] as usize];
            self.used += usize::from(open.state as usize >= HIT);
            assert!(self.used <= CARDS, "shoe exhausted");
            self.count += i32::from(open.count + next.count);
            let state = next.state as usize;
            *score = if state == SPLIT {
                self.split(s, rank, i, extras)
            } else {
                self.finish(s, state)
            };
            active |= needs_dealer(*score);
        }
        for &(_, score) in extras.iter() {
            active |= needs_dealer(score);
        }
        let d = if active {
            self.finish(dealer, house.state as usize)
        } else {
            BUST
        };
        let pay = &t.payout[d];
        for (i, score) in scores.into_iter().enumerate() {
            earnings[i] += pay[score] * half_bet;
        }
        for &(seat, score) in extras.iter() {
            earnings[seat] += pay[score] * half_bet;
        }
    }
}

pub fn simulate(rounds: i32, seed: u64) -> [i64; PLAYERS] {
    play(&Tables::new(), rounds, seed)
}

// Keep the large lookup tables out of the simulation loop's stack frame.
#[inline(never)]
fn play(tables: &Tables, mut rounds: i32, mut seed: u64) -> [i64; PLAYERS] {
    use Rank::*;

    let mut earnings = [0; PLAYERS];
    let mut extras = Vec::with_capacity(PLAYERS * (MAX_HANDS - 1));
    let mut original = [Ten; CARDS + 1];
    let values = [
        Ace, Two, Three, Four, Five, Six, Seven, Eight, Nine, Ten, Ten, Ten, Ten,
    ];
    for i in 0..CARDS {
        original[CARDS - 1 - i] = values[i % values.len()];
    }
    while rounds > 0 {
        let mut shoe = Shoe {
            cards: original,
            used: 0,
            count: 0,
        };
        shoe.shuffle(&mut seed);
        while rounds > 0 && CARDS - shoe.used >= CUT {
            shoe.round(tables, &mut earnings, &mut extras);
            rounds -= 1;
        }
    }
    earnings
}
