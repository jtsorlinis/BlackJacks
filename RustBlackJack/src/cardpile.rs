use crate::card::Card;
use crate::deck::Deck;
use std::time;

pub struct CardPile {
    #[allow(dead_code)]
    pub m_decks: i32,
    pub m_cards: Vec<*mut Card>,
    pub m_original_cards: Vec<*mut Card>,
    pub state: u32,
}

impl CardPile {
    pub fn new(decks: i32) -> CardPile {
        let mut c = Vec::<*mut Card>::with_capacity(decks as usize * 52);
        for _ in 0..decks {
            let mut temp = Deck::new();
            c.append(&mut temp.m_cards);
        }
        let mut cp = CardPile {
            m_decks: decks,
            m_original_cards: c.clone(),
            m_cards: c,
            state: time::SystemTime::now()
                .duration_since(time::SystemTime::UNIX_EPOCH)
                .unwrap()
                .as_secs() as u32,
        };

        cp.refresh();

        cp
    }

    // From https://github.com/bryc/code/blob/master/jshash/PRNGs.md
    #[inline(always)]
    fn splitmix32(state: u32) -> u32 {
        let mut t = (state ^ (state >> 16)).wrapping_mul(0x21f0aaad);
        t = (t ^ (t >> 15)).wrapping_mul(0x735a2d97);
        t ^ (t >> 15)
    }

    // Scale a 32-bit random number down to 0..s-1
    #[inline(always)]
    fn rand_range(state: u32, s: usize) -> usize {
        ((Self::splitmix32(state) as u64 * s as u64) >> 32) as usize
    }

    // pub fn print(&self) -> String {
    //     self.m_cards[0].print();
    //     let mut output = String::default();
    //     for card in self.m_cards.iter() {
    //         output += card.print();
    //     }
    //     return output;
    // }

    pub fn shuffle(&mut self) {
        let mut next = self.state;
        for i in (1..self.m_cards.len()).rev() {
            next = next.wrapping_add(0x9e3779b9);
            let j = Self::rand_range(next, i + 1);
            self.m_cards.swap(i, j);
        }
        self.state = next;
    }

    pub fn refresh(&mut self) {
        self.m_cards.clone_from(&self.m_original_cards);
    }
}
