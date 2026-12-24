use crate::tables::{
    ACE, BUST, DOUBLED_OFFSET, HI_LO, HIT_BASE, NATURAL, Rank, SPLIT, Strategy, Tables,
};

pub const BET: i64 = 10;
const PLAYERS: usize = 5;
const MAX_HANDS: usize = 4;
const CARDS: usize = 52 * 8;
const CUT_CARDS: usize = 52;

fn needs_dealer(score: usize) -> bool {
    (score > NATURAL) & (score != DOUBLED_OFFSET)
}

struct Shoe {
    cards: [Rank; CARDS + 1],
    used: usize,
    running_count: i32,
}

#[inline]
fn splitmix32(seed: &mut u32) -> u32 {
    *seed = seed.wrapping_add(0x9e3779b9);
    let mut t = (*seed ^ (*seed >> 16)).wrapping_mul(0x21f0aaad);
    t = (t ^ (t >> 15)).wrapping_mul(0x735a2d97);
    t ^ (t >> 15)
}

#[inline]
fn index_below(seed: &mut u32, n: usize) -> usize {
    ((u64::from(splitmix32(seed)) * n as u64) >> 32) as usize
}

impl Shoe {
    fn shuffle(&mut self, seed: &mut u32) {
        for i in 0..CARDS - 1 {
            let j = CARDS - 1 - index_below(seed, CARDS - i);
            self.cards.swap(i, j);
        }
    }

    #[inline]
    fn take_card(&mut self) -> usize {
        assert!(self.used < CARDS, "shoe exhausted");
        let card = self.cards[self.used];
        self.used += 1;
        card as usize
    }

    #[inline]
    fn finish_hand(&mut self, strategy: &Strategy, mut state: usize) -> usize {
        while state >= HIT_BASE {
            let next = strategy.draw[state][self.take_card()];
            self.running_count += i32::from(next.count_delta);
            state = next.state as usize;
        }
        state
    }

    #[inline(never)]
    fn split_hand(
        &mut self,
        strategy: &Strategy,
        rank: usize,
        seat: usize,
        extras: &mut Vec<(usize, usize)>,
    ) -> usize {
        let mut total_hands = 2;
        let mut finished = 0;
        let mut first = 0;
        while finished < total_hands {
            let card = self.take_card();
            self.running_count += i32::from(HI_LO[card]);
            let mut state = strategy.opening[rank][card].state as usize;
            if rank == ACE {
                state = if card == ACE { 12 } else { ACE + card };
            } else if state == SPLIT {
                if total_hands < MAX_HANDS {
                    total_hands += 1;
                    continue;
                }
                state = strategy.without_split[rank];
            }
            let score = self.finish_hand(strategy, state);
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
    fn play_round(
        &mut self,
        tables: &Tables,
        earnings: &mut [i64; PLAYERS],
        extras: &mut Vec<(usize, usize)>,
    ) {
        let true_count = self.running_count * 52 / (CARDS - self.used) as i32;
        let half_bet = BET / 2 * i64::from((true_count - 1).max(1));
        let start = self.used;
        self.used += 2 * (PLAYERS + 1);
        let upcard = self.cards[start + PLAYERS] as usize;
        let dealer = &tables.by_upcard[0];
        let strategy = &tables.by_upcard[upcard];
        let dealer_opening = dealer.opening[upcard][self.cards[self.used - 1] as usize];
        self.running_count += i32::from(dealer_opening.count_delta);
        if dealer_opening.state == 21 {
            for (i, balance) in earnings.iter_mut().enumerate() {
                let opening = strategy.opening[self.cards[start + i] as usize]
                    [self.cards[start + i + PLAYERS + 1] as usize];
                self.running_count += i32::from(opening.count_delta);
                if opening.state as usize != NATURAL {
                    *balance -= 2 * half_bet;
                }
            }
            return;
        }
        let mut scores = [0; PLAYERS];
        let mut dealer_needed = false;
        extras.clear();
        for (i, score) in scores.iter_mut().enumerate() {
            let rank = self.cards[start + i] as usize;
            let opening = strategy.opening[rank][self.cards[start + i + PLAYERS + 1] as usize];
            let next = strategy.draw[opening.state as usize][self.cards[self.used] as usize];
            self.used += usize::from(opening.state as usize >= HIT_BASE);
            assert!(self.used <= CARDS, "shoe exhausted");
            self.running_count += i32::from(opening.count_delta + next.count_delta);
            let mut state = next.state as usize;
            if state >= SPLIT {
                state = if state == SPLIT {
                    self.split_hand(strategy, rank, i, extras)
                } else {
                    self.finish_hand(strategy, state)
                };
            }
            *score = state;
            dealer_needed |= needs_dealer(state);
        }
        for &(_, score) in extras.iter() {
            dealer_needed |= needs_dealer(score);
        }
        let dealer_total = if dealer_needed {
            self.finish_hand(dealer, dealer_opening.state as usize)
        } else {
            BUST
        };
        let payout_row = &tables.payout[dealer_total];
        for (i, score) in scores.into_iter().enumerate() {
            earnings[i] += payout_row[score] * half_bet;
        }
        for &(seat, score) in extras.iter() {
            earnings[seat] += payout_row[score] * half_bet;
        }
    }
}

pub fn simulate(rounds: i32, mut seed: u32) -> [i64; PLAYERS] {
    use Rank::*;

    let tables = Tables::new();
    let mut earnings = [0; PLAYERS];
    let mut extras = Vec::with_capacity(PLAYERS * (MAX_HANDS - 1));
    let mut original = [Ten; CARDS + 1];
    let values = [
        Ace, Two, Three, Four, Five, Six, Seven, Eight, Nine, Ten, Ten, Ten, Ten,
    ];
    for i in 0..CARDS {
        original[CARDS - 1 - i] = values[i % values.len()];
    }
    let rounds = i64::from(rounds);
    let interval = if rounds > 1000 { rounds / 100 } else { 0 };
    let mut next_progress = interval;
    let mut played = 0;
    while played < rounds {
        let mut shoe = Shoe {
            cards: original,
            used: 0,
            running_count: 0,
        };
        shoe.shuffle(&mut seed);
        while played < rounds && CARDS - shoe.used >= CUT_CARDS {
            played += 1;
            if played == next_progress {
                eprint!("\tProgress: {}%\r", played * 100 / rounds);
                next_progress += interval;
            }
            shoe.play_round(&tables, &mut earnings, &mut extras);
        }
    }
    earnings
}
