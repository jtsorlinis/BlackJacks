import * as rules from "./tables.ts";

const {
  ACE, BUST, DOUBLED_OFFSET, HI_LO, HIT_BASE, NATURAL, SCORE_COUNT, SPLIT,
  buildTables, stateOf, countDelta,
} = rules;

export const BET = 10;
const PLAYERS = 5, MAX_HANDS = 4, CARDS = 52 * 8, CUT_CARDS = 52;

function needsDealer(score: number): boolean {
  return score > NATURAL && score !== DOUBLED_OFFSET;
}

const original = new Uint8Array(CARDS + 1);
const values = [11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10];
for (let i = 0; i < CARDS; i++) original[CARDS - 1 - i] = values[i % 13];
original[CARDS] = 10;

function seededShuffle(cards: Uint8Array, seed: bigint): bigint {
  const mask = (1n << 64n) - 1n;
  for (let i = 0; i < CARDS - 1; i++) {
    const n = BigInt(CARDS - i);
    while (true) {
      seed = (seed + 0xa0761d6478bd642fn) & mask;
      const x = seed * (seed ^ 0xe7037ed1a0b428dbn);
      const scaled = ((x >> 64n) ^ (x & mask)) * n;
      const lo = scaled & mask;
      if (lo < n && lo < (1n << 64n) % n) continue;
      const j = CARDS - 1 - Number(scaled >> 64n);
      const tmp = cards[i];
      cards[i] = cards[j];
      cards[j] = tmp;
      break;
    }
  }
  return seed;
}

class Shoe {
  cards = new Uint8Array(CARDS + 1);
  used = 0;
  runningCount = 0;
  scores = new Uint8Array(PLAYERS);
  extras = Array.from({ length: PLAYERS * (MAX_HANDS - 1) }, () => ({ seat: 0, score: 0 }));
  extraCount = 0;

  shuffle(seed?: bigint) {
    this.used = this.runningCount = 0;
    const cards = this.cards;
    cards.set(original);
    if (seed !== undefined) return seededShuffle(cards, seed);
    for (let i = 0; i < CARDS - 1; i++) {
      const j = CARDS - 1 - Math.trunc(Math.random() * (CARDS - i));
      const tmp = cards[i];
      cards[i] = cards[j];
      cards[j] = tmp;
    }
    return undefined;
  }

  takeCard() {
    if (this.used >= CARDS) throw new Error("Shoe exhausted");
    return this.cards[this.used++];
  }

  finishHand(strategy: rules.Strategy, state: number) {
    while (state >= HIT_BASE) {
      const next = strategy.draw(state, this.takeCard());
      this.runningCount += countDelta(next);
      state = stateOf(next);
    }
    return state;
  }

  splitHand(strategy: rules.Strategy, rank: number, seat: number) {
    let totalHands = 2, finished = 0, first = 0;
    while (finished < totalHands) {
      const card = this.takeCard();
      this.runningCount += HI_LO[card];
      let state = stateOf(strategy.opening(rank, card));
      if (rank === ACE) {
        state = card === ACE ? 12 : ACE + card;
      } else if (state === SPLIT) {
        if (totalHands < MAX_HANDS) {
          totalHands++;
          continue;
        }
        state = strategy.withoutSplit[rank];
      }
      const score = this.finishHand(strategy, state);
      if (finished === 0) first = score;
      else {
        const hand = this.extras[this.extraCount++];
        hand.seat = seat;
        hand.score = score;
      }
      finished++;
    }
    return first;
  }

  playRound(tables: rules.Tables, earnings: Float64Array) {
    const start = this.used, cards = this.cards;
    const halfBet = BET / 2 * Math.max(1, Math.trunc(this.runningCount * 52 / (CARDS - start)) - 1);
    this.used += 2 * (PLAYERS + 1);
    const secondDeal = start + PLAYERS + 1;
    const upcard = cards[start + PLAYERS];
    const { strategies, payout } = tables;
    const dealer = strategies[0], strategy = strategies[upcard];
    const dealerOpening = dealer.opening(upcard, cards[this.used - 1]);
    this.runningCount += countDelta(dealerOpening);
    if (stateOf(dealerOpening) === 21) {
      for (let i = 0; i < PLAYERS; i++) {
        const opening = strategy.opening(cards[start + i], cards[secondDeal + i]);
        this.runningCount += countDelta(opening);
        if (stateOf(opening) !== NATURAL) earnings[i] -= 2 * halfBet;
      }
      return;
    }

    let dealerNeeded = false;
    this.extraCount = 0;
    for (let i = 0; i < PLAYERS; i++) {
      const rank = cards[start + i];
      const opening = strategy.opening(rank, cards[secondDeal + i]);
      const initial = stateOf(opening);
      const next = strategy.draw(initial, cards[this.used]);
      this.used += Number(initial >= HIT_BASE);
      if (this.used > CARDS) throw new Error("Shoe exhausted");
      this.runningCount += countDelta(opening) + countDelta(next);
      let state = stateOf(next);
      if (state >= SPLIT) {
        state = state === SPLIT ? this.splitHand(strategy, rank, i) : this.finishHand(strategy, state);
      }
      this.scores[i] = state;
      dealerNeeded ||= needsDealer(state);
    }
    for (let i = 0; i < this.extraCount; i++) {
      dealerNeeded ||= needsDealer(this.extras[i].score);
    }
    const dealerTotal = dealerNeeded ? this.finishHand(dealer, stateOf(dealerOpening)) : BUST;
    const payoutRow = dealerTotal * SCORE_COUNT;
    for (let i = 0; i < PLAYERS; i++) {
      earnings[i] += payout[payoutRow + this.scores[i]] * halfBet;
    }
    for (let i = 0; i < this.extraCount; i++) {
      const hand = this.extras[i];
      earnings[hand.seat] += payout[payoutRow + hand.score] * halfBet;
    }
  }
}

export function simulate(rounds: number, seed?: bigint) {
  const tables = buildTables();
  const shoe = new Shoe();
  const earnings = new Float64Array(PLAYERS);
  const interval = rounds > 1000 ? Math.floor(rounds / 100) : 0;
  let played = 0, nextProgress = interval;
  while (played < rounds) {
    seed = shoe.shuffle(seed);
    while (played < rounds && CARDS - shoe.used >= CUT_CARDS) {
      played++;
      if (played === nextProgress) {
        process.stderr.write(`\tProgress: ${Math.floor(played * 100 / rounds)}%\r`);
        nextProgress += interval;
      }
      shoe.playRound(tables, earnings);
    }
  }
  return earnings;
}
