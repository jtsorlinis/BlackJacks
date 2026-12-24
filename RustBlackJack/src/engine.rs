use crate::tables::{
    ACE, BUST, DEALER, DOUBLED_BUST, HI_LO, HIT_BASE, Payouts, RANKS, Rank, SPLIT, STAND_ALL,
    Strategy, Tables,
};

pub const BET: i64 = 10;
const PLAYERS: usize = 5;
const MAX_HANDS: usize = 4;
const DECK: usize = 52;
const CARDS: usize = 8 * DECK;
const CUT_CARDS: usize = 52;
const CARDS_DEALT: usize = 2 * (PLAYERS + 1);
const MAX_ROUNDS_PER_SHOE: usize = (CARDS - CUT_CARDS) / CARDS_DEALT + 1;
const GAMES: usize = 64;
const SEED_STEP: u32 = 0x9e3779b9;

type Shoe = [Rank; CARDS];

fn splitmix32(mut t: u32) -> u32 {
    t = (t ^ (t >> 16)).wrapping_mul(0x21f0aaad);
    t = (t ^ (t >> 15)).wrapping_mul(0x735a2d97);
    t ^ (t >> 15)
}

fn shuffle(cards: &mut Shoe, seed: u32) {
    for start in (0..CARDS).step_by(DECK) {
        let mut targets = [0; DECK];
        for (k, target) in targets.iter_mut().enumerate() {
            let i = (start + k) as u32;
            let random = splitmix32(seed.wrapping_add((i + 1).wrapping_mul(SEED_STEP)));
            let index = (u64::from(random) * u64::from(CARDS as u32 - i)) >> 32;
            *target = CARDS as u32 - 1 - index as u32;
        }
        for (k, target) in targets.into_iter().enumerate() {
            cards.swap(start + k, target as usize);
        }
    }
}

struct Game<'a> {
    cards: Shoe,
    used: usize,
    running_count: i32,
    half_bet: i64,
    deal: usize,
    strategy: &'a Strategy,
    hands: [u8; PLAYERS + 1],
    extras: Vec<(usize, u8)>,
    earnings: [i64; PLAYERS],
}

impl<'a> Game<'a> {
    fn new(strategies: &'a [Strategy; RANKS]) -> Self {
        Self {
            cards: [Rank::Ten; CARDS],
            used: 0,
            running_count: 0,
            half_bet: 0,
            deal: 0,
            strategy: &strategies[STAND_ALL],
            hands: [0; PLAYERS + 1],
            extras: Vec::with_capacity(PLAYERS * (MAX_HANDS - 1)),
            earnings: [0; PLAYERS],
        }
    }

    fn take_card(&mut self) -> Rank {
        let card = self.cards[self.used];
        self.used += 1;
        card
    }

    fn draw_card(&mut self, state: u8) -> u8 {
        let step = self.strategy.draw[state as usize][self.take_card() as usize];
        self.running_count += i32::from(step.count_delta);
        step.state
    }

    fn split_hand(&mut self, seat: usize) -> u8 {
        let rank = self.cards[self.deal + seat] as usize;
        let mut total_hands = 2;
        let mut finished = 0;
        let mut first = 0;
        while finished < total_hands {
            let card = self.take_card() as usize;
            self.running_count += i32::from(HI_LO[card]);
            let mut state = self.strategy.opening[rank][card].state;
            if rank == ACE {
                state = if card == ACE { 12 } else { (ACE + card) as u8 };
            } else if state == SPLIT {
                if total_hands < MAX_HANDS {
                    total_hands += 1;
                    continue;
                }
                state = self.strategy.without_split[rank];
            }
            while state >= HIT_BASE {
                state = self.draw_card(state);
            }
            if finished == 0 {
                first = state;
            } else {
                self.extras.push((seat, state));
            }
            finished += 1;
        }
        first
    }

    fn deal(&mut self, strategies: &'a [Strategy; RANKS]) {
        let true_count = self.running_count * 52 / (CARDS - self.used) as i32;
        self.half_bet = BET / 2 * i64::from((true_count - 1).max(1));
        self.deal = self.used;
        self.used += CARDS_DEALT;
        self.extras.clear();

        let (first, second) = self.cards[self.deal..self.used].split_at(PLAYERS + 1);
        let upcard = first[PLAYERS] as usize;
        let dealer = strategies[DEALER].opening[upcard][second[PLAYERS] as usize];
        let dealer_wins = dealer.state == 21;
        self.strategy = &strategies[if dealer_wins { STAND_ALL } else { upcard }];
        self.hands[PLAYERS] = dealer.state;
        self.running_count += i32::from(dealer.count_delta);
        for seat in 0..PLAYERS {
            let opening = self.strategy.opening[first[seat] as usize][second[seat] as usize];
            self.hands[seat] = opening.state;
            self.running_count += i32::from(opening.count_delta);
        }
    }

    fn start_dealer(&mut self, strategies: &'a [Strategy; RANKS]) {
        let mut needed = false;
        for &score in &self.hands[..PLAYERS] {
            needed |= score > DOUBLED_BUST;
        }
        for &(_, score) in &self.extras {
            needed |= score > DOUBLED_BUST;
        }
        if !needed {
            self.hands[PLAYERS] = BUST;
        }
        self.strategy = &strategies[DEALER];
    }

    fn settle(&mut self, payouts: &Payouts) {
        let payout = &payouts[self.hands[PLAYERS] as usize];
        for seat in 0..PLAYERS {
            self.earnings[seat] += i64::from(payout[self.hands[seat] as usize]) * self.half_bet;
        }
        for &(seat, score) in &self.extras {
            self.earnings[seat] += i64::from(payout[score as usize]) * self.half_bet;
        }
    }
}

fn finish_hands(games: &mut [Game], active: &[usize], seat: usize) {
    let mut drawing = [0; GAMES];
    let mut unfinished = 0;
    for &g in active {
        drawing[unfinished] = g;
        unfinished += usize::from(games[g].hands[seat] >= SPLIT);
    }
    while unfinished > 0 {
        let drawn = unfinished;
        unfinished = 0;
        for i in 0..drawn {
            let g = drawing[i];
            let game = &mut games[g];
            let mut state = game.hands[seat];
            state = if state == SPLIT {
                game.split_hand(seat)
            } else {
                game.draw_card(state)
            };
            game.hands[seat] = state;
            drawing[unfinished] = g;
            unfinished += usize::from(state >= HIT_BASE);
        }
    }
}

fn play_shoes<'a>(games: &mut [Game<'a>], max_rounds: usize, tables: &'a Tables) -> usize {
    let mut active: [usize; GAMES] = std::array::from_fn(|g| g);
    let mut count = games.len();
    let mut played = 0;
    while count > 0 && played < max_rounds {
        played += count;
        for &g in &active[..count] {
            games[g].deal(&tables.strategies);
        }
        for seat in 0..PLAYERS {
            finish_hands(games, &active[..count], seat);
        }
        for &g in &active[..count] {
            games[g].start_dealer(&tables.strategies);
        }
        finish_hands(games, &active[..count], PLAYERS);
        let mut open = 0;
        for i in 0..count {
            let g = active[i];
            games[g].settle(&tables.payouts);
            active[open] = g;
            open += usize::from(CARDS - games[g].used >= CUT_CARDS);
        }
        count = open;
    }
    played
}

pub fn simulate(rounds: i32, mut seed: u32) -> [i64; PLAYERS] {
    use Rank::*;

    let tables = Tables::new();
    let mut original = [Ten; CARDS];
    let values = [
        Ace, Two, Three, Four, Five, Six, Seven, Eight, Nine, Ten, Ten, Ten, Ten,
    ];
    for i in 0..CARDS {
        original[CARDS - 1 - i] = values[i % values.len()];
    }
    let mut games: Vec<Game> = (0..GAMES).map(|_| Game::new(&tables.strategies)).collect();
    let rounds = rounds as usize;
    let interval = if rounds > 1000 { rounds / 100 } else { 0 };
    let mut next_progress = interval;
    let mut played = 0;
    while played < rounds {
        let left = rounds - played;
        let count = if left >= GAMES * MAX_ROUNDS_PER_SHOE {
            GAMES
        } else {
            1
        };
        for game in &mut games[..count] {
            game.cards = original;
            shuffle(&mut game.cards, seed);
            seed = seed.wrapping_add((CARDS as u32 - 1).wrapping_mul(SEED_STEP));
            game.used = 0;
            game.running_count = 0;
        }
        played += play_shoes(&mut games[..count], left, &tables);
        while interval > 0 && next_progress <= played {
            eprint!("\tProgress: {}%\r", next_progress * 100 / rounds);
            next_progress += interval;
        }
    }
    let mut earnings = [0; PLAYERS];
    for game in &games {
        for (total, amount) in earnings.iter_mut().zip(game.earnings) {
            *total += amount;
        }
    }
    earnings
}
