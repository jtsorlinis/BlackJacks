import { array2dToMap, stratHard, stratSoft, stratSplit } from "./strategies.ts";

export const BET = 10;
const PLAYERS = 5, MAX_HANDS = 4, CARDS = 52 * 8, CUT = 52;
const ACE = 11, RANKS = 12;
const STRIDE = 16;
const HI_LO = [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1];

const BUST = 0, NATURAL = 1, TOTALS = 22, DOUBLED = TOTALS;
const SPLIT = 2 * TOTALS, HIT = SPLIT + 1;
const DOUBLE_DOWN = HIT + 2 * TOTALS, STATES = DOUBLE_DOWN + 2 * TOTALS;
const hard = array2dToMap(stratHard);
const soft = array2dToMap(stratSoft);
const pairs = array2dToMap(stratSplit);

function addCard(total: number, isSoft: boolean, card: number): [number, boolean] {
  if (card === ACE && (isSoft || total >= 11)) card = 1;
  isSoft ||= card === ACE;
  total += card;
  return total > 21 && isSoft ? [total - 10, false] : [total, isSoft];
}

function decide(up: number, total: number, isSoft: boolean, initial: boolean, pair = 0) {
  if (total > 21) return BUST;
  const hand = total + (isSoft ? TOTALS : 0);
  if (!up) return total >= 17 ? total : HIT + hand;
  if (total === 21) return initial ? NATURAL : 21;
  const action = pair && pair !== 5 && pair !== 10
    ? pairs[pair * RANKS + up] : (isSoft ? soft : hard)[total * RANKS + up];
  if (action === "P") return SPLIT;
  if (action === "S") return total;
  if (action === "D") {
    if (initial) return DOUBLE_DOWN + hand;
    if (isSoft && total === 18) return 18;
  }
  return HIT + hand;
}

class Strategy {
  open = new Int16Array(RANKS * STRIDE);
  draw = new Int16Array(STATES * STRIDE);
  noSplit = new Uint8Array(RANKS);

  constructor(up: number) {
    for (let a = 2; a <= ACE; a++) {
      for (let b = 2; b <= ACE; b++) {
        const [total, isSoft] = addCard(a, a === ACE, b);
        const state = decide(up, total, isSoft, true, a === b ? a : 0);
        this.open[a * STRIDE + b] = state | ((HI_LO[a] + HI_LO[b]) << 8);
        if (state === SPLIT && a !== ACE) this.noSplit[a] = decide(up, total, isSoft, true);
      }
    }
    for (let state = 0; state < STATES; state++) {
      for (let c = 2; c <= ACE; c++) {
        const index = state * STRIDE + c;
        if (state < HIT) {
          this.draw[index] = state;
          continue;
        }
        const hand = (state - HIT) % (2 * TOTALS);
        const [total, isSoft] = addCard(hand % TOTALS, hand >= TOTALS, c);
        const next = state >= DOUBLE_DOWN ? DOUBLED + (total > 21 ? BUST : total)
          : decide(up, total, isSoft, false);
        this.draw[index] = next | (HI_LO[c] << 8);
      }
    }
  }
}

function needsDealer(score: number): boolean {
  return score > NATURAL && score !== DOUBLED;
}

const strategies = Array.from({ length: RANKS }, (_, up) => new Strategy(up));
const payout = new Int8Array(TOTALS * SPLIT);
for (let d = 0; d < TOTALS; d++) {
  for (let p = 0; p < SPLIT; p++) {
    const total = p % TOTALS, stake = p >= DOUBLED ? 4 : 2;
    payout[d * SPLIT + p] = p === NATURAL ? 3
      : total === BUST ? -stake : Math.sign(total - d) * stake;
  }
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
  count = 0;
  scores = new Uint8Array(PLAYERS);
  extras = Array.from({ length: PLAYERS * (MAX_HANDS - 1) }, () => ({ seat: 0, score: 0 }));
  extraCount = 0;

  shuffle(seed?: bigint) {
    this.used = this.count = 0;
    const cards = this.cards;
    cards.set(original);
    if (seed !== undefined) return seededShuffle(cards, seed);
    for (let i = 0; i < CARDS - 1; i++) {
      const j = CARDS - 1 - Math.floor(Math.random() * (CARDS - i));
      const tmp = cards[i];
      cards[i] = cards[j];
      cards[j] = tmp;
    }
    return undefined;
  }

  take() {
    if (this.used >= CARDS) throw new Error("Shoe exhausted");
    return this.cards[this.used++];
  }

  finish(s: Strategy, state: number) {
    while (state >= HIT) {
      const next = s.draw[state * STRIDE + this.take()];
      this.count += next >> 8;
      state = next & 255;
    }
    return state;
  }

  splitHand(s: Strategy, rank: number, seat: number) {
    let hands = 2, first = 0;
    for (let i = 0; i < hands; i++) {
      const card = this.take();
      this.count += HI_LO[card];
      let state = s.open[rank * STRIDE + card] & 255;
      if (rank === ACE) {
        state = card === ACE ? 12 : ACE + card;
      } else if (state === SPLIT) {
        if (hands < MAX_HANDS) {
          hands++;
          i--;
          continue;
        }
        state = s.noSplit[rank];
      }
      const score = this.finish(s, state);
      if (!i) first = score;
      else {
        const hand = this.extras[this.extraCount++];
        hand.seat = seat;
        hand.score = score;
      }
    }
    return first;
  }

  round(earnings: Float64Array) {
    const start = this.used, cards = this.cards;
    const halfBet = BET / 2 * Math.max(1, Math.trunc(this.count * 52 / (CARDS - start)) - 1);
    this.used += 2 * (PLAYERS + 1);
    const up = cards[start + PLAYERS];
    const dealer = strategies[0], s = strategies[up];
    const house = dealer.open[up * STRIDE + cards[this.used - 1]];
    this.count += house >> 8;
    if ((house & 255) === 21) {
      for (let i = 0; i < PLAYERS; i++) {
        const open = s.open[cards[start + i] * STRIDE + cards[start + i + PLAYERS + 1]];
        this.count += open >> 8;
        if ((open & 255) !== NATURAL) earnings[i] -= 2 * halfBet;
      }
      return;
    }

    let active = false;
    this.extraCount = 0;
    for (let i = 0; i < PLAYERS; i++) {
      const rank = cards[start + i];
      const open = s.open[rank * STRIDE + cards[start + i + PLAYERS + 1]];
      const next = s.draw[(open & 255) * STRIDE + cards[this.used]];
      this.used += Number((open & 255) >= HIT);
      if (this.used > CARDS) throw new Error("Shoe exhausted");
      this.count += (open >> 8) + (next >> 8);
      let state = next & 255;
      if (state >= SPLIT) {
        state = state === SPLIT ? this.splitHand(s, rank, i) : this.finish(s, state);
      }
      this.scores[i] = state;
      active ||= needsDealer(state);
    }
    for (let i = 0; i < this.extraCount; i++) {
      active ||= needsDealer(this.extras[i].score);
    }
    const row = (active ? this.finish(dealer, house & 255) : BUST) * SPLIT;
    for (let i = 0; i < PLAYERS; i++) {
      earnings[i] += payout[row + this.scores[i]] * halfBet;
    }
    for (let i = 0; i < this.extraCount; i++) {
      const hand = this.extras[i];
      earnings[hand.seat] += payout[row + hand.score] * halfBet;
    }
  }
}

export function simulate(rounds: number, seed?: bigint) {
  const shoe = new Shoe();
  const earnings = new Float64Array(PLAYERS);
  const interval = rounds > 1000 ? Math.floor(rounds / 100) : 0;
  let played = 0, nextProgress = interval;
  while (played < rounds) {
    seed = shoe.shuffle(seed);
    while (played < rounds && CARDS - shoe.used >= CUT) {
      played++;
      if (played === nextProgress) {
        process.stderr.write(`\tProgress: ${Math.floor(played * 100 / rounds)}%\r`);
        nextProgress += interval;
      }
      shoe.round(earnings);
    }
  }
  return earnings;
}
