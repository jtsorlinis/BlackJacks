#include "engine.h"

#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { ACE = 11, RANKS = 12, MAX_HANDS = 4 };

// A finished hand is a score (0..21), optionally offset for a doubled bet.
// Hit and double-down states store the total and whether an ace counts as 11.
enum {
  BUST = 0,
  NATURAL = 1,
  TOTALS = 22,
  DOUBLED = TOTALS,
  SPLIT = 2 * TOTALS,
  HIT = SPLIT + 1,
  DOUBLE_DOWN = HIT + 2 * TOTALS,
  STATES = DOUBLE_DOWN + 2 * TOTALS
};

typedef struct {
  uint8_t state;
  int8_t count;
} Step;

// Pad lookup rows to a power of two for indexing by state and card.
typedef Step Row[16];

typedef struct {
  Row open[RANKS];
  Row draw[STATES];
  uint8_t no_split[RANKS];
} Strategy;

static Strategy players[RANKS], dealer;
static int8_t payouts[TOTALS][SPLIT];
static uint8_t original[CARDS];

static int hi_lo(int card) {
  return (card <= 6) - (card >= 10);
}

static int add_card(int total, bool *soft, int card) {
  if (card == ACE && (*soft || total >= 11)) card = 1;
  *soft |= card == ACE;
  total += card;
  if (total > 21 && *soft) {
    total -= 10;
    *soft = false;
  }
  return total;
}

static int decide(Charts charts, int up, int total, bool is_soft,
                  bool initial, int pair) {
  if (total > 21) return BUST;
  int hand = TOTALS * is_soft + total;
  if (!up) return total >= 17 ? total : HIT + hand;  // Dealer stands on soft 17.
  if (total == 21) return initial ? NATURAL : 21;
  const char *chart = is_soft ? charts.soft : charts.hard;
  char action = pair && pair != 5 && pair != 10
                    ? charts.pairs[pair * RANKS + up]
                    : chart[total * RANKS + up];
  if (action == 'P') return SPLIT;
  if (action == 'D') {
    if (initial) return DOUBLE_DOWN + hand;
    action = is_soft && total == 18 ? 'S' : 'H';
  }
  return action == 'S' ? total : HIT + hand;
}

static void make_strategy(Strategy *s, Charts charts, int up) {
  for (int a = 2; a <= ACE; a++) {
    for (int b = 2; b <= ACE; b++) {
      bool is_soft = a == ACE;
      int total = add_card(a, &is_soft, b);
      int state = decide(charts, up, total, is_soft, true, a == b ? a : 0);
      s->open[a][b] = (Step){state, hi_lo(a) + hi_lo(b)};
      if (state == SPLIT && a != ACE)
        s->no_split[a] = decide(charts, up, total, is_soft, true, 0);
    }
  }
  for (int state = 0; state < STATES; state++) {
    for (int card = 2; card <= ACE; card++) {
      // A finished hand peeks at the next card without consuming it.
      if (state < HIT) {
        s->draw[state][card] = (Step){state, 0};
        continue;
      }
      int hand = (state - HIT) % (2 * TOTALS);
      bool is_soft = hand >= TOTALS;
      // A playable hand has at least two cards.
      if (hand % TOTALS < (is_soft ? 12 : 4)) continue;
      int total = add_card(hand % TOTALS, &is_soft, card);
      int next = state >= DOUBLE_DOWN
          ? DOUBLED + (total > 21 ? BUST : total)
          : decide(charts, up, total, is_soft, false, 0);
      s->draw[state][card] = (Step){next, hi_lo(card)};
    }
  }
}

void init_tables(Charts charts) {
  for (int up = 2; up <= ACE; up++) make_strategy(&players[up], charts, up);
  make_strategy(&dealer, charts, 0);

  // Pay in half-bets. Dealer natural is handled before any players act.
  for (int d = 0; d <= 21; d++) {
    for (int p = 0; p < SPLIT; p++) {
      int total = p % TOTALS;
      int stake = p >= DOUBLED ? 4 : 2;
      int outcome = (total > d) - (total < d);
      if (total == BUST) outcome = -1;
      payouts[d][p] = p == NATURAL ? 3 : stake * outcome;
    }
  }
  // The original pops from the back. Mirror the starting deck and shuffle.
  // The strategy never splits tens, so 10, J, Q and K are interchangeable.
  for (int i = 0; i < CARDS; i++) {
    int rank = i % 13;
    original[CARDS - 1 - i] = !rank ? ACE : rank >= 10 ? 10 : rank + 1;
  }
}

// Wyrand and unbiased multiply-high range reduction.
// https://github.com/lemire/testingRNG and https://github.com/lemire/FastShuffleExperiments
static inline __uint128_t sample(uint64_t *seed, unsigned n) {
  uint64_t x = (*seed += RNG_STEP);
  __uint128_t product = (__uint128_t)x * (x ^ UINT64_C(0xe7037ed1a0b428db));
  uint64_t random = (product >> 64) ^ (uint64_t)product;
  return (__uint128_t)random * n;
}

__attribute__((cold, noinline))
static unsigned retry(uint64_t *seed, uint64_t n, __uint128_t scaled) {
  // Keep the division off the common path.
  uint64_t threshold = -n % n;
  while ((uint64_t)scaled < threshold) scaled = sample(seed, n);
  return scaled >> 64;
}

static inline unsigned index_below(uint64_t *seed, unsigned n) {
  __uint128_t scaled = sample(seed, n);
  if ((uint64_t)scaled < n) return retry(seed, n, scaled);
  return scaled >> 64;
}

void shuffle(Shoe *shoe, uint64_t *seed) {
  memcpy(shoe->cards, original, sizeof(original));
  // Generate a few indices together, then swap in Fisher-Yates order.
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
  shoe->cards[CARDS] = 10;
  shoe->used = 0;
  shoe->count = 0;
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

static inline int draw_until_done(const Strategy *s, int state, Shoe *shoe) {
  while (state >= HIT) {
    Step step = s->draw[state][take_card(shoe)];
    shoe->count += step.count;
    state = step.state;
  }
  return state;
}

// Every resplit leaves another copy of the same rank waiting to be played.
__attribute__((noinline))
static int split(const Strategy *s, int rank, int seat, Shoe *shoe,
                 Extra *extras, int *length) {
  int hands = 2;
  int first = 0;
  for (int i = 0; i < hands; i++) {
    int card = take_card(shoe);
    shoe->count += hi_lo(card);
    int state = s->open[rank][card].state;
    if (rank == ACE) {
      // One card per split ace. A ten here pays even money.
      state = card == ACE ? 12 : ACE + card;
    } else if (state == SPLIT) {
      if (hands < MAX_HANDS) {
        hands++;
        i--;
        continue;
      }
      state = s->no_split[rank];
    }
    int score = draw_until_done(s, state, shoe);
    if (!i) first = score;
    else extras[(*length)++] = (Extra){seat, score};
  }
  return first;
}

#ifdef __clang__
__attribute__((always_inline))
#endif
void play_round(Shoe *restrict shoe, Results *restrict results) {
  int true_count = shoe->count * 52 / (CARDS - shoe->used);
  int half_bet = BET / 2 * (true_count >= 2 ? true_count - 1 : 1);
  const uint8_t *deal = shoe->cards + shoe->used;
  shoe->used += 2 * (PLAYERS + 1);
  results->rounds++;

  // Betting is over. The hole card always becomes visible before the next bet.
  int up = deal[PLAYERS];
  const Strategy *s = &players[up];
  Step house = dealer.open[up][deal[2 * PLAYERS + 1]];
  shoe->count += house.count;
  if (house.state == 21) {
    for (int i = 0; i < PLAYERS; i++) {
      Step open = s->open[deal[i]][deal[i + PLAYERS + 1]];
      shoe->count += open.count;
      results->earnings[i] -= (open.state != NATURAL) * 2 * half_bet;
    }
    return;
  }

  int scores[PLAYERS];
  Extra extra[PLAYERS * (MAX_HANDS - 1)];
  int length = 0;
  // Each seat usually needs zero or one draw. Only take the longer path
  // for a split or a hand still in play after its first hit.
  bool active = false;
  for (int i = 0; i < PLAYERS; i++) {
    int a = deal[i], b = deal[i + PLAYERS + 1];
    Step open = s->open[a][b];
    Step next = s->draw[open.state][shoe->cards[shoe->used]];
    shoe->used += open.state >= HIT;
    if (shoe->used > CARDS) exhausted();
    shoe->count += open.count + next.count;
    int state = next.state;
    if (state >= SPLIT) {
      state = state == SPLIT
                  ? split(s, a, i, shoe, extra, &length)
                  : draw_until_done(s, state, shoe);
    }
    scores[i] = state;
    active |= state > NATURAL && state != DOUBLED;
  }
  for (int i = 0; i < length; i++)
    active |= extra[i].score > NATURAL && extra[i].score != DOUBLED;

  // Skip dealer draws when every hand has busted or has a natural.
  int d = active ? draw_until_done(&dealer, house.state, shoe) : BUST;
  const int8_t *pay = payouts[d];
  for (int i = 0; i < PLAYERS; i++)
    results->earnings[i] += pay[scores[i]] * half_bet;
  for (int i = 0; i < length; i++)
    results->earnings[extra[i].seat] += pay[extra[i].score] * half_bet;
}

void play_shoe(uint64_t *seed, Results *results, int64_t limit) {
  Shoe shoe;
  shuffle(&shoe, seed);
  while (CARDS - shoe.used >= CUT && results->rounds < limit)
    play_round(&shoe, results);
}
