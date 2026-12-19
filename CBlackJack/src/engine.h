#pragma once

#include <stdint.h>

enum { PLAYERS = 5, CARDS = 8 * 52, CUT = 52, BET = 10 };
#define RNG_STEP UINT64_C(0xa0761d6478bd642f)

typedef struct {
  const char *hard, *soft, *pairs;
} Charts;

typedef struct {
  uint8_t cards[CARDS + 1];  // One extra slot for a non-consuming peek.
  int used, count;
} Shoe;

typedef struct {
  int64_t rounds;
  int64_t earnings[PLAYERS];
} Results;

// Build the read-only tables before playing the first shoe.
void init_tables(Charts charts);
void shuffle(Shoe *shoe, uint64_t *seed);
void play_round(Shoe *shoe, Results *results);
void play_shoe(uint64_t *seed, Results *results, int64_t limit);
