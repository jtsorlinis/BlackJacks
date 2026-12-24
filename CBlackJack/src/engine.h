#pragma once

#include <stdio.h>
#include <string.h>

#include "tables.h"

enum {
  PLAYERS = 5,
  MAX_HANDS = 4,
  DECK = 52,
  CARDS = 8 * DECK,
  CUT_CARDS = 52,
  CARDS_DEALT = 2 * (PLAYERS + 1),
  MAX_ROUNDS_PER_SHOE = (CARDS - CUT_CARDS) / CARDS_DEALT + 1,
  GAMES = 64,
  BET = 10
};

static const uint32_t SEED_STEP = 0x9e3779b9;

typedef struct {
  uint8_t seat, score;
} Extra;

typedef struct {
  uint8_t cards[CARDS];
  int used, running_count, half_bet;
  const uint8_t *deal;
  const Strategy *strategy;
  uint8_t hands[PLAYERS + 1];
  Extra extras[PLAYERS * (MAX_HANDS - 1)];
  int extra_count;
  int64_t earnings[PLAYERS];
} Game;

static uint32_t splitmix32(uint32_t t) {
  t = (t ^ (t >> 16)) * 0x21f0aaad;
  t = (t ^ (t >> 15)) * 0x735a2d97;
  return t ^ (t >> 15);
}

static void shuffle(uint8_t cards[CARDS], uint32_t seed) {
  for (uint32_t start = 0; start < CARDS; start += DECK) {
    uint32_t targets[DECK];
    for (uint32_t k = 0; k < DECK; k++) {
      uint32_t i = start + k;
      uint64_t random = splitmix32(seed + (i + 1) * SEED_STEP);
      targets[k] = CARDS - 1 - (uint32_t)(random * (CARDS - i) >> 32);
    }
    for (uint32_t k = 0; k < DECK; k++) {
      uint8_t tmp = cards[start + k];
      cards[start + k] = cards[targets[k]];
      cards[targets[k]] = tmp;
    }
  }
}

__attribute__((cold, noreturn))
static void exhausted(void) {
  fputs("Shoe exhausted during a round\n", stderr);
  exit(EXIT_FAILURE);
}

static int take_card(Game *game) {
  if (game->used >= CARDS) exhausted();
  return game->cards[game->used++];
}

static int draw_card(Game *game, int state) {
  Step step = game->strategy->draw[state][take_card(game)];
  game->running_count += step.count_delta;
  return step.state;
}

static int split_hand(Game *game, int seat) {
  const Strategy *strategy = game->strategy;
  int rank = game->deal[seat], total_hands = 2, finished = 0, first = 0;
  while (finished < total_hands) {
    int card = take_card(game);
    game->running_count += hi_lo(card);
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
    while (state >= HIT_BASE) state = draw_card(game, state);
    if (finished == 0) first = state;
    else game->extras[game->extra_count++] = (Extra){seat, state};
    finished++;
  }
  return first;
}

static void deal(Game *game) {
  int true_count = game->running_count * 52 / (CARDS - game->used);
  game->half_bet = BET / 2 * (true_count >= 2 ? true_count - 1 : 1);
  game->deal = game->cards + game->used;
  game->used += CARDS_DEALT;
  game->extra_count = 0;

  const uint8_t *first = game->deal, *second = first + PLAYERS + 1;
  int upcard = first[PLAYERS];
  Step dealer = strategies[DEALER].opening[upcard][second[PLAYERS]];
  game->strategy = &strategies[dealer.state == 21 ? STAND_ALL : upcard];
  game->hands[PLAYERS] = dealer.state;
  game->running_count += dealer.count_delta;
  for (int seat = 0; seat < PLAYERS; seat++) {
    Step opening = game->strategy->opening[first[seat]][second[seat]];
    game->hands[seat] = opening.state;
    game->running_count += opening.count_delta;
  }
}

static void finish_hands(Game *active[], int count, int seat) {
  Game *drawing[GAMES];
  int unfinished = 0;
  for (int i = 0; i < count; i++) {
    drawing[unfinished] = active[i];
    unfinished += active[i]->hands[seat] >= SPLIT;
  }
  while (unfinished > 0) {
    int drawn = unfinished;
    unfinished = 0;
    for (int i = 0; i < drawn; i++) {
      Game *game = drawing[i];
      int state = game->hands[seat];
      state = state == SPLIT ? split_hand(game, seat) : draw_card(game, state);
      game->hands[seat] = state;
      drawing[unfinished] = game;
      unfinished += state >= HIT_BASE;
    }
  }
}

static void start_dealer(Game *game) {
  bool needed = false;
  for (int i = 0; i < PLAYERS; i++) needed |= game->hands[i] > DOUBLED_BUST;
  for (int i = 0; i < game->extra_count; i++)
    needed |= game->extras[i].score > DOUBLED_BUST;
  if (!needed) game->hands[PLAYERS] = BUST;
  game->strategy = &strategies[DEALER];
}

static void settle(Game *game) {
  const int8_t *payout = payouts[game->hands[PLAYERS]];
  for (int i = 0; i < PLAYERS; i++)
    game->earnings[i] += payout[game->hands[i]] * game->half_bet;
  for (int i = 0; i < game->extra_count; i++) {
    Extra hand = game->extras[i];
    game->earnings[hand.seat] += payout[hand.score] * game->half_bet;
  }
}

static int64_t play_shoes(Game games[], int count, int64_t max_rounds) {
  Game *active[GAMES];
  for (int i = 0; i < count; i++) active[i] = &games[i];
  int64_t played = 0;
  while (count > 0 && played < max_rounds) {
    played += count;
    for (int i = 0; i < count; i++) deal(active[i]);
    for (int seat = 0; seat < PLAYERS; seat++) finish_hands(active, count, seat);
    for (int i = 0; i < count; i++) start_dealer(active[i]);
    finish_hands(active, count, PLAYERS);
    int open = 0;
    for (int i = 0; i < count; i++) {
      Game *game = active[i];
      settle(game);
      active[open] = game;
      open += CARDS - game->used >= CUT_CARDS;
    }
    count = open;
  }
  return played;
}

static void simulate(int rounds, uint32_t seed, int64_t earnings[PLAYERS]) {
  static Game games[GAMES];
  init_tables();
  uint8_t original[CARDS];
  const uint8_t values[] = {ACE, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10};
  for (int i = 0; i < CARDS; i++) original[CARDS - 1 - i] = values[i % 13];

  int interval = rounds > 1000 ? rounds / 100 : 0;
  int64_t played = 0, next_progress = interval;
  while (played < rounds) {
    int64_t left = rounds - played;
    int count = left >= GAMES * MAX_ROUNDS_PER_SHOE ? GAMES : 1;
    for (int i = 0; i < count; i++) {
      memcpy(games[i].cards, original, sizeof original);
      shuffle(games[i].cards, seed);
      seed += (CARDS - 1) * SEED_STEP;
      games[i].used = games[i].running_count = 0;
    }
    played += play_shoes(games, count, left);
    while (interval > 0 && next_progress <= played) {
      fprintf(stderr, "\tProgress: %d%%\r", (int)(next_progress * 100 / rounds));
      next_progress += interval;
    }
  }
  for (int i = 0; i < GAMES; i++)
    for (int seat = 0; seat < PLAYERS; seat++)
      earnings[seat] += games[i].earnings[seat];
}
