#include "cardpile.h"

#include <stdint.h>
#include <stdio.h>
#include <time.h>

#include "card.h"
#include "vector.h"

char* ranks[] = {"A", "2", "3",  "4", "5", "6", "7",
                 "8", "9", "10", "J", "Q", "K"};
char* suits[] = {"Clubs", "Hearts", "Spades", "Diamonds"};

uint32_t state;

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

void CardPile__init(CardPile* cp, int numdecks) {
  state = time(NULL);
  Vector__init(&cp->m_original_cards, 52 * numdecks);
  Vector__init(&cp->m_cards, 52 * numdecks);
  for (int i = 0; i < numdecks; i++) {
    for (int suit = 0; suit < 4; suit++) {
      for (int rank = 0; rank < 13; rank++) {
        Vector__push(&cp->m_original_cards,
                     Card__new(ranks[rank], suits[suit]));
      }
    }
  }
  CardPile__refresh(cp);
}

void CardPile__refresh(CardPile* self) {
  Vector__copy(&self->m_original_cards, &self->m_cards);
}

void CardPile__print(CardPile* self) {
  for (int i = 0; i < self->m_cards.size; i++) {
    printf("%s", ((Card*)self->m_cards.items[i])->m_rank);
  }
  printf("\n");
}

void CardPile__shuffle(CardPile* self) {
  uint32_t next = state;
  for (int i = self->m_cards.size - 1; i > 0; i--) {
    next += 0x9e3779b9;
    int j = rand_range(next, i + 1);
    Card* temp = self->m_cards.items[i];
    self->m_cards.items[i] = self->m_cards.items[j];
    self->m_cards.items[j] = temp;
  }
  state = next;
}