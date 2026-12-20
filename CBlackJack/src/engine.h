#pragma once

#include <stdio.h>

#include "tables.h"

enum { PLAYERS = 5, MAX_HANDS = 4, CARDS = 8 * 52, CUT_CARDS = 52, BET = 10 };
#define RNG_STEP UINT64_C(0xa0761d6478bd642f)

static inline __uint128_t sample(uint64_t *seed, unsigned n) {
  uint64_t x = (*seed += RNG_STEP);
  __uint128_t product = (__uint128_t)x * (x ^ UINT64_C(0xe7037ed1a0b428db));
  uint64_t random = (product >> 64) ^ (uint64_t)product;
  return (__uint128_t)random * n;
}

__attribute__((cold, noinline))
static unsigned retry(uint64_t *seed, uint64_t n, __uint128_t scaled) {
  uint64_t threshold = -n % n;
  while ((uint64_t)scaled < threshold) scaled = sample(seed, n);
  return scaled >> 64;
}

static inline unsigned index_below(uint64_t *seed, unsigned n) {
  __uint128_t scaled = sample(seed, n);
  if ((uint64_t)scaled < n) return retry(seed, n, scaled);
  return scaled >> 64;
}

typedef struct {
  uint8_t cards[CARDS + 1];
  int used, running_count;
} Shoe;

static void shuffle(Shoe *shoe, uint64_t *seed) {
  enum { BATCH = 5 };
  for (int i = 0; i < CARDS - 1; i += BATCH) {
    int remaining = CARDS - 1 - i;
    int n = remaining < BATCH ? remaining : BATCH;
    unsigned targets[BATCH];
    for (int k = 0; k < n; k++)
      targets[k] = CARDS - 1 - index_below(seed, CARDS - i - k);
    for (int k = 0; k < n; k++) {
      uint8_t tmp = shoe->cards[i + k];
      shoe->cards[i + k] = shoe->cards[targets[k]];
      shoe->cards[targets[k]] = tmp;
    }
  }
}

__attribute__((cold, noreturn))
static void exhausted(void) {
  fputs("Shoe exhausted during a round\n", stderr);
  exit(EXIT_FAILURE);
}

static inline int take_card(Shoe *shoe) {
  if (shoe->used >= CARDS) exhausted();
  return shoe->cards[shoe->used++];
}

typedef struct {
  uint8_t seat, score;
} Extra;

static inline int finish_hand(const Strategy *strategy, int state, Shoe *shoe) {
  while (state >= HIT_BASE) {
    Step step = strategy->draw[state][take_card(shoe)];
    shoe->running_count += step.count_delta;
    state = step.state;
  }
  return state;
}

__attribute__((noinline))
static int split_hand(const Strategy *strategy, int rank, int seat, Shoe *shoe,
                      Extra *extras, int *extra_count) {
  int total_hands = 2, finished = 0, first = 0;
  while (finished < total_hands) {
    int card = take_card(shoe);
    shoe->running_count += hi_lo(card);
    int state = strategy->opening[rank][card].state;
    if (rank == ACE) {
      state = card == ACE ? 12 : ACE + card;
    } else if (state == SPLIT) {
      if (total_hands < MAX_HANDS) {
        total_hands++;
        continue;
      }
      state = strategy->without_split[rank];
    }
    int score = finish_hand(strategy, state, shoe);
    if (finished == 0) first = score;
    else extras[(*extra_count)++] = (Extra){seat, score};
    finished++;
  }
  return first;
}

static inline bool needs_dealer(int score) {
  return score > NATURAL && score != DOUBLED_OFFSET;
}

#ifdef __clang__
__attribute__((always_inline))
#endif
static inline void play_round(Shoe *restrict shoe, int64_t *restrict earnings) {
  int true_count = shoe->running_count * 52 / (CARDS - shoe->used);
  int half_bet = BET / 2 * (true_count >= 2 ? true_count - 1 : 1);
  const uint8_t *deal = shoe->cards + shoe->used;
  shoe->used += 2 * (PLAYERS + 1);

  int upcard = deal[PLAYERS];
  const Strategy *strategy = &by_upcard[upcard];
  Step dealer_opening = dealer.opening[upcard][deal[2 * PLAYERS + 1]];
  shoe->running_count += dealer_opening.count_delta;
  if (dealer_opening.state == 21) {
    for (int i = 0; i < PLAYERS; i++) {
      Step opening = strategy->opening[deal[i]][deal[i + PLAYERS + 1]];
      shoe->running_count += opening.count_delta;
      earnings[i] -= (opening.state != NATURAL) * 2 * half_bet;
    }
    return;
  }

  int scores[PLAYERS];
  Extra extras[PLAYERS * (MAX_HANDS - 1)];
  int extra_count = 0;
  bool dealer_needed = false;
  for (int i = 0; i < PLAYERS; i++) {
    int first = deal[i], second = deal[i + PLAYERS + 1];
    Step opening = strategy->opening[first][second];
    Step next = strategy->draw[opening.state][shoe->cards[shoe->used]];
    shoe->used += opening.state >= HIT_BASE;
    if (shoe->used > CARDS) exhausted();
    shoe->running_count += opening.count_delta + next.count_delta;
    int state = next.state;
    if (state >= SPLIT) {
      state = state == SPLIT
                  ? split_hand(strategy, first, i, shoe, extras, &extra_count)
                  : finish_hand(strategy, state, shoe);
    }
    scores[i] = state;
    dealer_needed |= needs_dealer(state);
  }
  for (int i = 0; i < extra_count; i++)
    dealer_needed |= needs_dealer(extras[i].score);

  int dealer_total = dealer_needed
      ? finish_hand(&dealer, dealer_opening.state, shoe)
      : BUST;
  const int8_t *payout_row = payouts[dealer_total];
  for (int i = 0; i < PLAYERS; i++)
    earnings[i] += payout_row[scores[i]] * half_bet;
  for (int i = 0; i < extra_count; i++)
    earnings[extras[i].seat] += payout_row[extras[i].score] * half_bet;
}

static void simulate(int rounds, uint64_t seed, int64_t earnings[PLAYERS]) {
  init_tables();
  Shoe original = {0};
  const uint8_t values[] = {ACE, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10};
  for (int i = 0; i < CARDS; i++) original.cards[CARDS - 1 - i] = values[i % 13];
  original.cards[CARDS] = 10;

  int interval = rounds > 1000 ? rounds / 100 : 0;
  int64_t played = 0, next_progress = interval;
  while (played < rounds) {
    Shoe shoe = original;
    shuffle(&shoe, &seed);
    while (played < rounds && CARDS - shoe.used >= CUT_CARDS) {
      played++;
      if (played == next_progress) {
        fprintf(stderr, "\tProgress: %d%%\r", (int)(played * 100 / rounds));
        next_progress += interval;
      }
      play_round(&shoe, earnings);
    }
  }
}
