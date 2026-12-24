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

pub const STAND_ALL: usize = 0;
pub const DEALER: usize = 1;
pub const ACE: usize = Rank::Ace as usize;
pub const RANKS: usize = ACE + 1;
pub const HI_LO: [i8; RANKS] = [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1];

pub const BUST: u8 = 0;
const NATURAL: u8 = 1;
pub const DOUBLED_BUST: u8 = 2;
const TOTAL_COUNT: usize = 22;
const DOUBLED_OFFSET: usize = TOTAL_COUNT;
const SCORE_COUNT: usize = 2 * TOTAL_COUNT;
pub const SPLIT: u8 = SCORE_COUNT as u8;
pub const HIT_BASE: u8 = SPLIT + 1;
const DOUBLE_DOWN_BASE: u8 = HIT_BASE + 2 * TOTAL_COUNT as u8;
const STATE_COUNT: u8 = DOUBLE_DOWN_BASE + 2 * TOTAL_COUNT as u8;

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
    pub without_split: [u8; RANKS],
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

fn decide(upcard: usize, total: usize, soft: bool, is_opening: bool, pair: usize) -> u8 {
    if total > 21 {
        return BUST;
    }
    let hand_index = (total + TOTAL_COUNT * usize::from(soft)) as u8;
    let total_score = total as u8;
    if upcard == STAND_ALL || upcard == DEALER && total >= 17 {
        return total_score;
    }
    if upcard == DEALER {
        return HIT_BASE + hand_index;
    }
    if total == 21 {
        return if is_opening { NATURAL } else { total_score };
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
        'S' => total_score,
        'D' if is_opening => DOUBLE_DOWN_BASE + hand_index,
        'D' if soft && total == 18 => total_score,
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
                    state,
                    count_delta: HI_LO[first] + HI_LO[second],
                };
                if state == SPLIT && first != ACE {
                    strategy.without_split[first] = decide(upcard, total, soft, true, 0);
                }
            }
        }
        for state in HIT_BASE..STATE_COUNT {
            let hand_index = usize::from(state - HIT_BASE) % (2 * TOTAL_COUNT);
            for card in 2..=ACE {
                let (total, soft) =
                    add_card(hand_index % TOTAL_COUNT, hand_index >= TOTAL_COUNT, card);
                let next = if state < DOUBLE_DOWN_BASE {
                    decide(upcard, total, soft, false, 0)
                } else if total > 21 {
                    DOUBLED_BUST
                } else {
                    (DOUBLED_OFFSET + total) as u8
                };
                strategy.draw[state as usize][card] = Step {
                    state: next,
                    count_delta: HI_LO[card],
                };
            }
        }
        strategy
    }
}

pub type Payouts = [[i8; SCORE_COUNT]; TOTAL_COUNT];

pub struct Tables {
    pub strategies: [Strategy; RANKS],
    pub payouts: Payouts,
}

impl Tables {
    pub fn new() -> Self {
        let mut payouts = [[0; SCORE_COUNT]; TOTAL_COUNT];
        for (dealer_total, payout) in payouts.iter_mut().enumerate() {
            for total in 0..TOTAL_COUNT {
                let outcome = total.cmp(&dealer_total) as i8;
                payout[total] = 2 * outcome;
                payout[DOUBLED_OFFSET + total] = 4 * outcome;
            }
            payout[BUST as usize] = -2;
            payout[NATURAL as usize] = 3;
            payout[DOUBLED_BUST as usize] = -4;
        }
        Self {
            strategies: std::array::from_fn(Strategy::new),
            payouts,
        }
    }
}
