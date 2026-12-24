#include "cardpile.h"

#include <chrono>

uint32_t state =
    std::chrono::high_resolution_clock::now().time_since_epoch().count();

// From https://github.com/bryc/code/blob/master/jshash/PRNGs.md
uint32_t splitmix32(uint32_t state) {
  uint32_t t = (state ^ (state >> 16)) * 0x21f0aaad;
  t = (t ^ (t >> 15)) * 0x735a2d97;
  return t ^ (t >> 15);
}

// Scale a 32-bit random number down to 0..s-1
uint32_t rand_range(uint32_t state, uint32_t s) {
  return ((uint64_t)splitmix32(state) * s) >> 32;
}

CardPile::CardPile(const int num_of_decks) {
  for (auto x = 0; x < num_of_decks; x++) {
    Deck temp_deck;
    m_cards_.insert(m_cards_.end(), temp_deck.m_cards_.begin(),
                    temp_deck.m_cards_.end());
  }
  m_original_cards_ = m_cards_;
}

void CardPile::refresh() { m_cards_ = m_original_cards_; }

std::string CardPile::print() {
  std::string output;
  for (auto& i : m_cards_) {
    output += i->print() + "\n";
  }
  return output;
}

void CardPile::shuffle() {
  // Fisher yates
  auto next = state;
  for (auto i = static_cast<int>(m_cards_.size()) - 1; i > 0; i--) {
    next += 0x9e3779b9;
    const auto j = rand_range(next, i + 1);
    std::swap(m_cards_[i], m_cards_[j]);
  }
  state = next;
}
