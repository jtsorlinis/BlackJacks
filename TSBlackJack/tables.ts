import { array2dToMap, stratHard, stratSoft, stratSplit } from "./strategies.ts";

export const STAND_ALL = 0, DEALER = 1, ACE = 11, RANKS = 12;
const STRIDE = 16;
export const HI_LO = [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1];

export const BUST = 0, NATURAL = 1, DOUBLED_BUST = 2;
const TOTAL_COUNT = 22, DOUBLED_OFFSET = TOTAL_COUNT;
export const SCORE_COUNT = 2 * TOTAL_COUNT;
export const SPLIT = SCORE_COUNT, HIT_BASE = SPLIT + 1;
const DOUBLE_DOWN_BASE = HIT_BASE + 2 * TOTAL_COUNT;
const STATE_COUNT = DOUBLE_DOWN_BASE + 2 * TOTAL_COUNT;

type Charts = { hard: string[]; soft: string[]; pairs: string[] };

function addCard(total: number, isSoft: boolean, card: number): [number, boolean] {
  if (card === ACE && (isSoft || total >= 11)) card = 1;
  isSoft ||= card === ACE;
  total += card;
  return total > 21 && isSoft ? [total - 10, false] : [total, isSoft];
}

function decide(
  charts: Charts, upcard: number, total: number, isSoft: boolean, isOpening: boolean, pair = 0
) {
  if (total > 21) return BUST;
  const handIndex = total + (isSoft ? TOTAL_COUNT : 0);
  if (upcard === STAND_ALL) return total;
  if (upcard === DEALER) return total >= 17 ? total : HIT_BASE + handIndex;
  if (total === 21) return isOpening ? NATURAL : 21;
  const { hard, soft, pairs } = charts;
  const action = pair && pair !== 5 && pair !== 10
    ? pairs[pair * RANKS + upcard] : (isSoft ? soft : hard)[total * RANKS + upcard];
  if (action === "P") return SPLIT;
  if (action === "S") return total;
  if (action === "D") {
    if (isOpening) return DOUBLE_DOWN_BASE + handIndex;
    if (isSoft && total === 18) return 18;
  }
  return HIT_BASE + handIndex;
}

export function stateOf(step: number): number {
  return step & 255;
}

export function countDelta(step: number): number {
  return step >> 8;
}

function packStep(state: number, countDelta: number): number {
  return state | (countDelta << 8);
}

export class Strategy {
  private openings = new Int16Array(RANKS * STRIDE);
  private draws = new Int16Array(STATE_COUNT * STRIDE);
  withoutSplit = new Uint8Array(RANKS);

  constructor(charts: Charts, upcard: number) {
    for (let first = 2; first <= ACE; first++) {
      for (let second = 2; second <= ACE; second++) {
        const [total, isSoft] = addCard(first, first === ACE, second);
        const state = decide(charts, upcard, total, isSoft, true, first === second ? first : 0);
        this.openings[first * STRIDE + second] = packStep(state, HI_LO[first] + HI_LO[second]);
        if (state === SPLIT && first !== ACE) {
          this.withoutSplit[first] = decide(charts, upcard, total, isSoft, true);
        }
      }
    }
    for (let state = HIT_BASE; state < STATE_COUNT; state++) {
      for (let card = 2; card <= ACE; card++) {
        const handIndex = (state - HIT_BASE) % (2 * TOTAL_COUNT);
        const [total, isSoft] = addCard(handIndex % TOTAL_COUNT, handIndex >= TOTAL_COUNT, card);
        const next = state >= DOUBLE_DOWN_BASE ? (total > 21 ? DOUBLED_BUST : DOUBLED_OFFSET + total)
          : decide(charts, upcard, total, isSoft, false);
        this.draws[state * STRIDE + card] = packStep(next, HI_LO[card]);
      }
    }
  }

  opening(first: number, second: number) {
    return this.openings[first * STRIDE + second];
  }

  draw(state: number, card: number) {
    return this.draws[state * STRIDE + card];
  }
}

export function buildTables() {
  const charts = {
    hard: array2dToMap(stratHard),
    soft: array2dToMap(stratSoft),
    pairs: array2dToMap(stratSplit),
  };
  const strategies = Array.from({ length: RANKS }, (_, upcard) => new Strategy(charts, upcard));
  const payouts = new Int8Array(TOTAL_COUNT * SCORE_COUNT);
  for (let dealerTotal = 0; dealerTotal < TOTAL_COUNT; dealerTotal++) {
    const payout = payouts.subarray(dealerTotal * SCORE_COUNT);
    for (let total = 0; total < TOTAL_COUNT; total++) {
      payout[total] = 2 * Math.sign(total - dealerTotal);
      payout[DOUBLED_OFFSET + total] = 4 * Math.sign(total - dealerTotal);
    }
    payout[BUST] = -2;
    payout[NATURAL] = 3;
    payout[DOUBLED_BUST] = -4;
  }
  return { strategies, payouts };
}

export type Tables = ReturnType<typeof buildTables>;
