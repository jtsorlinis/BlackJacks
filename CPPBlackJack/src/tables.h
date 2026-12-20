#pragma once

#include <array>
#include <cstdint>

#include "strategies.h"

namespace {
struct Charts {
  std::vector<char> hard, soft, pairs;
};

enum { ACE = 11, RANKS = 12 };

enum {
  BUST = 0,
  NATURAL = 1,
  TOTAL_COUNT = 22,
  DOUBLED_OFFSET = TOTAL_COUNT,
  SCORE_COUNT = 2 * TOTAL_COUNT,
  SPLIT = SCORE_COUNT,
  HIT_BASE = SPLIT + 1,
  DOUBLE_DOWN_BASE = HIT_BASE + 2 * TOTAL_COUNT,
  STATE_COUNT = DOUBLE_DOWN_BASE + 2 * TOTAL_COUNT
};

struct Step {
  uint8_t state;
  int8_t count_delta;
  constexpr Step(int state = 0, int count_delta = 0) : state(state), count_delta(count_delta) {}
};

struct Strategy {
  using Row = Step[16];
  Row opening[RANKS];
  Row draw[STATE_COUNT];
  uint8_t without_split[RANKS];
};

struct Tables {
  Strategy by_upcard[RANKS], dealer;
  int8_t payouts[TOTAL_COUNT][SCORE_COUNT];
  Tables();
};

static int hi_lo(int card) {
  return (card <= 6) - (card >= 10);
}

static int add_card(int total, bool& soft, int card) {
  if (card == ACE && (soft || total >= 11)) card = 1;
  soft |= card == ACE;
  total += card;
  if (total > 21 && soft) {
    total -= 10;
    soft = false;
  }
  return total;
}

static int decide(const Charts& charts, int upcard, int total, bool is_soft,
                  bool is_opening, int pair) {
  if (total > 21) return BUST;
  int hand_index = TOTAL_COUNT * is_soft + total;
  if (upcard == 0) return total >= 17 ? total : HIT_BASE + hand_index;
  if (total == 21) return is_opening ? NATURAL : 21;
  const auto& chart = is_soft ? charts.soft : charts.hard;
  char action = pair && pair != 5 && pair != 10
                    ? charts.pairs[pair * RANKS + upcard]
                    : chart[total * RANKS + upcard];
  if (action == 'P') return SPLIT;
  if (action == 'D') {
    if (is_opening) return DOUBLE_DOWN_BASE + hand_index;
    action = is_soft && total == 18 ? 'S' : 'H';
  }
  return action == 'S' ? total : HIT_BASE + hand_index;
}

static void make_strategy(Strategy& strategy, const Charts& charts, int upcard) {
  for (int first = 2; first <= ACE; first++) {
    for (int second = 2; second <= ACE; second++) {
      bool is_soft = first == ACE;
      int total = add_card(first, is_soft, second);
      int state = decide(charts, upcard, total, is_soft, true, first == second ? first : 0);
      strategy.opening[first][second] = Step{state, hi_lo(first) + hi_lo(second)};
      if (state == SPLIT && first != ACE)
        strategy.without_split[first] = decide(charts, upcard, total, is_soft, true, 0);
    }
  }
  for (int state = 0; state < STATE_COUNT; state++) {
    for (int card = 2; card <= ACE; card++) {
      if (state < HIT_BASE) {
        strategy.draw[state][card] = Step{state, 0};
        continue;
      }
      int hand_index = (state - HIT_BASE) % (2 * TOTAL_COUNT);
      bool is_soft = hand_index >= TOTAL_COUNT;
      if (hand_index % TOTAL_COUNT < (is_soft ? 12 : 4)) continue;
      int total = add_card(hand_index % TOTAL_COUNT, is_soft, card);
      int next = state >= DOUBLE_DOWN_BASE
          ? DOUBLED_OFFSET + (total > 21 ? BUST : total)
          : decide(charts, upcard, total, is_soft, false, 0);
      strategy.draw[state][card] = Step{next, hi_lo(card)};
    }
  }
}

Tables::Tables() {
  const Charts charts{vec_to_map(strat_hard), vec_to_map(strat_soft),
                      vec_to_map(strat_split)};
  for (int upcard = 2; upcard <= ACE; upcard++)
    make_strategy(by_upcard[upcard], charts, upcard);
  make_strategy(dealer, charts, 0);

  for (int dealer_total = 0; dealer_total <= 21; dealer_total++) {
    for (int score = 0; score < SCORE_COUNT; score++) {
      int total = score % TOTAL_COUNT;
      int stake = score >= DOUBLED_OFFSET ? 4 : 2;
      int outcome = (total > dealer_total) - (total < dealer_total);
      if (total == BUST) outcome = -1;
      payouts[dealer_total][score] = score == NATURAL ? 3 : stake * outcome;
    }
  }
}
}
