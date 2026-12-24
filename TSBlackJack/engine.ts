import * as rules from "./tables.ts";

const {
  ACE, BUST, DEALER, DOUBLED_BUST, HI_LO, HIT_BASE, SCORE_COUNT, SPLIT, STAND_ALL,
  buildTables, stateOf, countDelta,
} = rules;

export const BET = 10;
const PLAYERS = 5, MAX_HANDS = 4, CARDS = 52 * 8, CUT_CARDS = 52;
const GAMES = 64, CARDS_DEALT = 2 * (PLAYERS + 1);
const MAX_ROUNDS_PER_SHOE = Math.floor((CARDS - CUT_CARDS) / CARDS_DEALT) + 1;
const SEED_STEP = 0x9e3779b9;

const original = new Uint8Array(CARDS);
const values = [11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10];
for (let i = 0; i < CARDS; i++) original[CARDS - 1 - i] = values[i % 13];

class Game {
  cards = new Uint8Array(CARDS);
  used = 0;
  runningCount = 0;
  halfBet = 0;
  deal = 0;
  strategy: rules.Strategy;
  hands = new Uint8Array(PLAYERS + 1);
  extras = Array.from({ length: PLAYERS * (MAX_HANDS - 1) }, () => ({ seat: 0, score: 0 }));
  extraCount = 0;
  earnings = new Float64Array(PLAYERS);

  constructor(strategy: rules.Strategy) {
    this.strategy = strategy;
  }

  shuffle(seed: number) {
    this.used = this.runningCount = 0;
    const cards = this.cards;
    cards.set(original);
    for (let i = 0; i < CARDS - 1; i++) {
      seed = (seed + SEED_STEP) | 0;
      let t = Math.imul(seed ^ (seed >>> 16), 0x21f0aaad);
      t = Math.imul(t ^ (t >>> 15), 0x735a2d97);
      t = (t ^ (t >>> 15)) >>> 0;
      const j = CARDS - 1 - ((t * (CARDS - i) / 2 ** 32) | 0);
      const tmp = cards[i];
      cards[i] = cards[j];
      cards[j] = tmp;
    }
    return seed;
  }

  takeCard() {
    if (this.used >= CARDS) throw new Error("Shoe exhausted");
    return this.cards[this.used++];
  }

  drawCard(state: number) {
    const next = this.strategy.draw(state, this.takeCard());
    this.runningCount += countDelta(next);
    return stateOf(next);
  }

  splitHand(seat: number) {
    const rank = this.cards[this.deal + seat];
    let totalHands = 2, finished = 0, first = 0;
    while (finished < totalHands) {
      const card = this.takeCard();
      this.runningCount += HI_LO[card];
      let state = stateOf(this.strategy.opening(rank, card));
      if (rank === ACE) {
        state = card === ACE ? 12 : ACE + card;
      } else if (state === SPLIT) {
        if (totalHands < MAX_HANDS) {
          totalHands++;
          continue;
        }
        state = this.strategy.withoutSplit[rank];
      }
      while (state >= HIT_BASE) state = this.drawCard(state);
      if (finished === 0) first = state;
      else {
        const hand = this.extras[this.extraCount++];
        hand.seat = seat;
        hand.score = state;
      }
      finished++;
    }
    return first;
  }

  dealRound(strategies: rules.Strategy[]) {
    const cards = this.cards, first = this.used, second = first + PLAYERS + 1;
    const trueCount = Math.trunc(this.runningCount * 52 / (CARDS - first));
    this.halfBet = BET / 2 * Math.max(1, trueCount - 1);
    this.deal = first;
    this.used += CARDS_DEALT;
    this.extraCount = 0;
    const upcard = cards[first + PLAYERS];
    const dealer = strategies[DEALER].opening(upcard, cards[second + PLAYERS]);
    this.strategy = strategies[stateOf(dealer) === 21 ? STAND_ALL : upcard];
    this.hands[PLAYERS] = stateOf(dealer);
    this.runningCount += countDelta(dealer);
    for (let seat = 0; seat < PLAYERS; seat++) {
      const opening = this.strategy.opening(cards[first + seat], cards[second + seat]);
      this.hands[seat] = stateOf(opening);
      this.runningCount += countDelta(opening);
    }
  }

  startDealer(strategies: rules.Strategy[]) {
    let needed = false;
    for (let i = 0; i < PLAYERS; i++) needed ||= this.hands[i] > DOUBLED_BUST;
    for (let i = 0; i < this.extraCount; i++) needed ||= this.extras[i].score > DOUBLED_BUST;
    if (!needed) this.hands[PLAYERS] = BUST;
    this.strategy = strategies[DEALER];
  }

  settle(payouts: Int8Array) {
    const row = this.hands[PLAYERS] * SCORE_COUNT;
    for (let i = 0; i < PLAYERS; i++) {
      this.earnings[i] += payouts[row + this.hands[i]] * this.halfBet;
    }
    for (let i = 0; i < this.extraCount; i++) {
      const hand = this.extras[i];
      this.earnings[hand.seat] += payouts[row + hand.score] * this.halfBet;
    }
  }
}

function finishHands(active: Game[], drawing: Game[], count: number, seat: number) {
  let unfinished = 0;
  for (let i = 0; i < count; i++) {
    drawing[unfinished] = active[i];
    unfinished += Number(active[i].hands[seat] >= SPLIT);
  }
  while (unfinished > 0) {
    const drawn = unfinished;
    unfinished = 0;
    for (let i = 0; i < drawn; i++) {
      const game = drawing[i];
      let state = game.hands[seat];
      state = state === SPLIT ? game.splitHand(seat) : game.drawCard(state);
      game.hands[seat] = state;
      drawing[unfinished] = game;
      unfinished += Number(state >= HIT_BASE);
    }
  }
}

function playShoes({ strategies, payouts }: rules.Tables, games: Game[], count: number, maxRounds: number) {
  const active = games.slice(0, count), drawing = games.slice(0, count);
  let played = 0;
  while (count > 0 && played < maxRounds) {
    played += count;
    for (let i = 0; i < count; i++) active[i].dealRound(strategies);
    for (let seat = 0; seat < PLAYERS; seat++) finishHands(active, drawing, count, seat);
    for (let i = 0; i < count; i++) active[i].startDealer(strategies);
    finishHands(active, drawing, count, PLAYERS);
    let open = 0;
    for (let i = 0; i < count; i++) {
      const game = active[i];
      game.settle(payouts);
      active[open] = game;
      open += Number(CARDS - game.used >= CUT_CARDS);
    }
    count = open;
  }
  return played;
}

export function simulate(rounds: number, seed: number) {
  const tables = buildTables();
  const games = Array.from({ length: GAMES }, () => new Game(tables.strategies[STAND_ALL]));
  const interval = rounds > 1000 ? Math.floor(rounds / 100) : 0;
  let played = 0, nextProgress = interval;
  while (played < rounds) {
    const left = rounds - played;
    const count = left >= GAMES * MAX_ROUNDS_PER_SHOE ? GAMES : 1;
    for (let i = 0; i < count; i++) seed = games[i].shuffle(seed);
    played += playShoes(tables, games, count, left);
    while (interval && nextProgress <= played) {
      process.stderr.write(`\tProgress: ${Math.floor(nextProgress * 100 / rounds)}%\r`);
      nextProgress += interval;
    }
  }
  const earnings = new Float64Array(PLAYERS);
  for (const game of games) game.earnings.forEach((amount, seat) => earnings[seat] += amount);
  return earnings;
}
