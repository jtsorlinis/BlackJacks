import time
from deck import Deck


class CardPile:
    def __init__(self, numofdecks):
        self.cards = []
        for _ in range(0, numofdecks):
            self.cards += Deck().cards
        self.original_cards = self.cards.copy()
        self.state = int(time.time())

    def print(self):
        string = ""
        for card in self.cards:
            string += str(card.print() + "\n")
        return string

    def shuffle(self):
        cards = self.cards
        state = self.state
        for i in range(len(cards) - 1, 0, -1):
            # splitmix32, inlined for speed
            # From https://github.com/bryc/code/blob/master/jshash/PRNGs.md
            state = (state + 0x9E3779B9) & 0xFFFFFFFF
            t = ((state ^ (state >> 16)) * 0x21F0AAAD) & 0xFFFFFFFF
            t = ((t ^ (t >> 15)) * 0x735A2D97) & 0xFFFFFFFF
            t ^= t >> 15
            # scale a 32-bit random number down to 0..i
            j = (t * (i + 1)) >> 32
            cards[i], cards[j] = cards[j], cards[i]
        self.state = state

    def refresh(self):
        self.cards = list(self.original_cards)
