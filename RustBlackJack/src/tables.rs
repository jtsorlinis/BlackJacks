use crate::strategies::{MAP_HARD, MAP_SOFT, MAP_SPLIT};

#[derive(Clone, Copy)]
#[repr(u8)]
pub enum Rank {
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

pub const ACE: usize = Rank::Ace as usize;
const RANKS: usize = ACE + 1;
pub const HI_LO: [i8; RANKS] = [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1];

pub const BUST: usize = 0;
pub const NATURAL: usize = 1;
const TOTAL_COUNT: usize = 22;
pub const DOUBLED_OFFSET: usize = TOTAL_COUNT;
const SCORE_COUNT: usize = 2 * TOTAL_COUNT;
pub const SPLIT: usize = SCORE_COUNT;
pub const HIT_BASE: usize = SPLIT + 1;
const DOUBLE_DOWN_BASE: usize = HIT_BASE + 2 * TOTAL_COUNT;
const STATE_COUNT: usize = DOUBLE_DOWN_BASE + 2 * TOTAL_COUNT;

#[derive(Clone, Copy, Default)]
pub struct Step {
    pub state: u8,
    pub count_delta: i8,
}

type Row = [Step; 16];

const DRAW_ROWS: usize = u8::MAX as usize + 1;

pub struct Strategy {
    pub opening: [Row; RANKS],
    pub draw: [Row; DRAW_ROWS],
    pub without_split: [usize; RANKS],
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

fn decide(upcard: usize, total: usize, soft: bool, is_opening: bool, pair: usize) -> usize {
    if total > 21 {
        return BUST;
    }
    let hand_index = total + TOTAL_COUNT * usize::from(soft);
    if upcard == 0 {
        return if total >= 17 {
            total
        } else {
            HIT_BASE + hand_index
        };
    }
    if total == 21 {
        return if is_opening { NATURAL } else { 21 };
    }
    let action = match pair {
        0 | 5 | 10 => {
            if soft {
                MAP_SOFT[total * RANKS + upcard]
            } else {
                MAP_HARD[total * RANKS + upcard]
            }
        }
        _ => MAP_SPLIT[pair * RANKS + upcard],
    };
    match action {
        'P' => SPLIT,
        'S' => total,
        'D' if is_opening => DOUBLE_DOWN_BASE + hand_index,
        'D' if soft && total == 18 => 18,
        _ => HIT_BASE + hand_index,
    }
}

impl Strategy {
    fn new(upcard: usize) -> Self {
        let mut strategy = Self {
            opening: [Row::default(); RANKS],
            draw: [Row::default(); DRAW_ROWS],
            without_split: [0; RANKS],
        };
        for first in 2..=ACE {
            for second in 2..=ACE {
                let (total, soft) = add_card(first, first == ACE, second);
                let state = decide(
                    upcard,
                    total,
                    soft,
                    true,
                    if first == second { first } else { 0 },
                );
                strategy.opening[first][second] = Step {
                    state: state as u8,
                    count_delta: HI_LO[first] + HI_LO[second],
                };
                if state == SPLIT && first != ACE {
                    strategy.without_split[first] = decide(upcard, total, soft, true, 0);
                }
            }
        }
        for (state, row) in strategy.draw[..STATE_COUNT].iter_mut().enumerate() {
            for card in 2..=ACE {
                if state < HIT_BASE {
                    row[card] = Step {
                        state: state as u8,
                        count_delta: 0,
                    };
                    continue;
                }
                let hand_index = (state - HIT_BASE) % (2 * TOTAL_COUNT);
                let (total, soft) =
                    add_card(hand_index % TOTAL_COUNT, hand_index >= TOTAL_COUNT, card);
                let next = if state >= DOUBLE_DOWN_BASE {
                    DOUBLED_OFFSET + if total > 21 { BUST } else { total }
                } else {
                    decide(upcard, total, soft, false, 0)
                };
                row[card] = Step {
                    state: next as u8,
                    count_delta: HI_LO[card],
                };
            }
        }
        strategy
    }
}

pub struct Tables {
    pub by_upcard: [Strategy; RANKS],
    pub payout: [[i64; SCORE_COUNT]; TOTAL_COUNT],
}

impl Tables {
    pub fn new() -> Self {
        let by_upcard = std::array::from_fn(Strategy::new);
        let payout = std::array::from_fn(|dealer| {
            std::array::from_fn(|score| {
                let total = score % TOTAL_COUNT;
                let stake = if score >= DOUBLED_OFFSET { 4 } else { 2 };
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
        Self { by_upcard, payout }
    }
}
