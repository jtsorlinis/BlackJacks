import type Card from "./card.ts";
import Deck from "./deck.ts";

let state = Date.now() | 0;

// From https://github.com/bryc/code/blob/master/jshash/PRNGs.md
function splitmix32(state: number): number {
  let t = Math.imul(state ^ (state >>> 16), 0x21f0aaad);
  t = Math.imul(t ^ (t >>> 15), 0x735a2d97);
  return (t ^ (t >>> 15)) >>> 0;
}

// Scale a 32-bit random number down to 0..s-1
function randRange(state: number, s: number): number {
  return Math.floor((splitmix32(state) * s) / 2 ** 32);
}

export default class CardPile {
  declare mCards: Card[];
  declare mOriginalCards: Card[];

  constructor(numofdecks: number) {
    this.mCards = [];
    this.mOriginalCards = [];
    for (let x = 0; x < numofdecks; x++) {
      const temp = new Deck();
      this.mCards.push(...temp.mCards);
    }
    this.mOriginalCards = [...this.mCards];
  }

  refresh(): void {
    this.mCards = [...this.mOriginalCards];
  }

  print(): string {
    let output = "";
    this.mCards.forEach((card) => {
      output += card.print();
    });
    return output;
  }

  shuffle(): void {
    const cards = this.mCards;
    let next = state;
    for (let i = cards.length - 1; i > 0; i--) {
      next = (next + 0x9e3779b9) | 0;
      const j = randRange(next, i + 1);
      const temp = cards[i];
      cards[i] = cards[j];
      cards[j] = temp;
    }
    state = next;
  }
}
