#pragma once

#include <algorithm>
#include <array>
#include <cstdio>
#include <span>
#include <stdexcept>
#include <vector>

#include "tables.h"

namespace {
constexpr int PLAYERS = 5;
constexpr int MAX_HANDS = 4;
constexpr int DECK = 52;
constexpr int CARDS = 8 * DECK;
constexpr int CUT_CARDS = 52;
constexpr int CARDS_DEALT = 2 * (PLAYERS + 1);
constexpr int MAX_ROUNDS_PER_SHOE = (CARDS - CUT_CARDS) / CARDS_DEALT + 1;
constexpr int GAMES = 64;
constexpr int BET = 10;
constexpr uint32_t SEED_STEP = 0x9e3779b9;

using Cards = std::array<uint8_t, CARDS>;
using Earnings = std::array<int64_t, PLAYERS>;

struct Extra {
  uint8_t seat, score;
};

struct Game {
  Cards cards;
  int used, running_count, half_bet;
  const uint8_t *deal;
  const Strategy *strategy;
  uint8_t hands[PLAYERS + 1];
  Extra extras[PLAYERS * (MAX_HANDS - 1)];
  int extra_count;
  Earnings earnings;
};

uint32_t splitmix32(uint32_t t) {
  t = (t ^ (t >> 16)) * 0x21f0aaad;
  t = (t ^ (t >> 15)) * 0x735a2d97;
  return t ^ (t >> 15);
}

void shuffle(Cards& cards, uint32_t seed) {
  for (uint32_t start = 0; start < CARDS; start += DECK) {
    uint32_t targets[DECK];
    for (uint32_t k = 0; k < DECK; k++) {
      uint32_t i = start + k;
      uint64_t random = splitmix32(seed + (i + 1) * SEED_STEP);
      targets[k] = CARDS - 1 - uint32_t(random * (CARDS - i) >> 32);
    }
    for (uint32_t k = 0; k < DECK; k++) std::swap(cards[start + k], cards[targets[k]]);
  }
}

int take_card(Game& game) {
  if (game.used >= CARDS) throw std::out_of_range("Shoe exhausted");
  return game.cards[game.used++];
}

int draw_card(Game& game, int state) {
  Step step = game.strategy->draw[state][take_card(game)];
  game.running_count += step.count_delta;
  return step.state;
}

int split_hand(Game& game, int seat) {
  const Strategy& strategy = *game.strategy;
  int rank = game.deal[seat], total_hands = 2, finished = 0, first = 0;
  while (finished < total_hands) {
    int card = take_card(game);
    game.running_count += hi_lo(card);
    int state = strategy.opening[rank][card].state;
    if (rank == ACE) {
      state = card == ACE ? 12 : ACE + card;
    } else if (state == SPLIT) {
      if (total_hands < MAX_HANDS) {
        total_hands++;
        continue;
      }
      state = strategy.without_split[rank];
    }
    while (state >= HIT_BASE) state = draw_card(game, state);
    if (finished == 0) first = state;
    else game.extras[game.extra_count++] = {uint8_t(seat), uint8_t(state)};
    finished++;
  }
  return first;
}

void deal(const Tables& tables, Game& game) {
  int true_count = game.running_count * 52 / (CARDS - game.used);
  game.half_bet = BET / 2 * std::max(1, true_count - 1);
  game.deal = game.cards.data() + game.used;
  game.used += CARDS_DEALT;
  game.extra_count = 0;

  const uint8_t *first = game.deal, *second = first + PLAYERS + 1;
  int upcard = first[PLAYERS];
  Step dealer = tables.strategies[DEALER].opening[upcard][second[PLAYERS]];
  game.strategy = &tables.strategies[dealer.state == 21 ? STAND_ALL : upcard];
  game.hands[PLAYERS] = dealer.state;
  game.running_count += dealer.count_delta;
  for (int seat = 0; seat < PLAYERS; seat++) {
    Step opening = game.strategy->opening[first[seat]][second[seat]];
    game.hands[seat] = opening.state;
    game.running_count += opening.count_delta;
  }
}

void finish_hands(std::span<Game *const> active, int seat) {
  Game *drawing[GAMES];
  int unfinished = 0;
  for (Game *game : active) {
    drawing[unfinished] = game;
    unfinished += game->hands[seat] >= SPLIT;
  }
  while (unfinished > 0) {
    int drawn = unfinished;
    unfinished = 0;
    for (int i = 0; i < drawn; i++) {
      Game *game = drawing[i];
      int state = game->hands[seat];
      state = state == SPLIT ? split_hand(*game, seat) : draw_card(*game, state);
      game->hands[seat] = state;
      drawing[unfinished] = game;
      unfinished += state >= HIT_BASE;
    }
  }
}

void start_dealer(const Tables& tables, Game& game) {
  bool needed = false;
  for (int i = 0; i < PLAYERS; i++) needed |= game.hands[i] > DOUBLED_BUST;
  for (int i = 0; i < game.extra_count; i++)
    needed |= game.extras[i].score > DOUBLED_BUST;
  if (!needed) game.hands[PLAYERS] = BUST;
  game.strategy = &tables.strategies[DEALER];
}

void settle(const Tables& tables, Game& game) {
  const int8_t *payout = tables.payouts[game.hands[PLAYERS]];
  for (int i = 0; i < PLAYERS; i++)
    game.earnings[i] += payout[game.hands[i]] * game.half_bet;
  for (int i = 0; i < game.extra_count; i++) {
    auto [seat, score] = game.extras[i];
    game.earnings[seat] += payout[score] * game.half_bet;
  }
}

int64_t play_shoes(const Tables& tables, std::span<Game> games, int64_t max_rounds) {
  std::array<Game *, GAMES> pointers;
  for (size_t i = 0; i < games.size(); i++) pointers[i] = &games[i];
  std::span active(pointers.data(), games.size());
  int64_t played = 0;
  while (!active.empty() && played < max_rounds) {
    played += active.size();
    for (Game *game : active) deal(tables, *game);
    for (int seat = 0; seat < PLAYERS; seat++) finish_hands(active, seat);
    for (Game *game : active) start_dealer(tables, *game);
    finish_hands(active, PLAYERS);
    size_t open = 0;
    for (Game *game : active) {
      settle(tables, *game);
      active[open] = game;
      open += CARDS - game->used >= CUT_CARDS;
    }
    active = active.first(open);
  }
  return played;
}

Earnings simulate(int rounds, uint32_t seed) {
  const Tables tables;
  Cards original;
  const uint8_t values[] = {ACE, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10};
  for (int i = 0; i < CARDS; i++) original[CARDS - 1 - i] = values[i % 13];

  std::vector<Game> games(GAMES);
  int interval = rounds > 1000 ? rounds / 100 : 0;
  int64_t played = 0, next_progress = interval;
  while (played < rounds) {
    int64_t left = rounds - played;
    int count = left >= GAMES * MAX_ROUNDS_PER_SHOE ? GAMES : 1;
    for (int i = 0; i < count; i++) {
      games[i].cards = original;
      shuffle(games[i].cards, seed);
      seed += (CARDS - 1) * SEED_STEP;
      games[i].used = games[i].running_count = 0;
    }
    played += play_shoes(tables, std::span(games).first(count), left);
    while (interval > 0 && next_progress <= played) {
      std::fprintf(stderr, "\tProgress: %d%%\r", int(next_progress * 100 / rounds));
      next_progress += interval;
    }
  }
  Earnings earnings{};
  for (const Game& game : games)
    for (int seat = 0; seat < PLAYERS; seat++) earnings[seat] += game.earnings[seat];
  return earnings;
}

}
