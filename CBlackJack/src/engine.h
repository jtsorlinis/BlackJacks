#pragma once

#include <stdint.h>

enum { PLAYERS = 5, CARDS = 8 * 52, CUT = 52, BET = 10 };
#define RNG_STEP UINT64_C(0xa0761d6478bd642f)

typedef struct {
  const char *hard, *soft, *pairs;
} Charts;

void init_tables(Charts charts);
void simulate(int rounds, uint64_t seed, int64_t earnings[PLAYERS]);
