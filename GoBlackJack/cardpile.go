package main

import (
	"strings"
	"time"
)

var state = uint32(time.Now().Unix())

// From https://github.com/bryc/code/blob/master/jshash/PRNGs.md
func splitmix32(state uint32) uint32 {
	t := (state ^ (state >> 16)) * 0x21f0aaad
	t = (t ^ (t >> 15)) * 0x735a2d97
	return t ^ (t >> 15)
}

// Scale a 32-bit random number down to 0..s-1
func rand_range(state uint32, s uint64) uint64 {
	return uint64(splitmix32(state)) * s >> 32
}

// CardPile class
type CardPile struct {
	MCards         []*Card
	mOriginalCards []*Card
}

// NewCardPile constructor
func NewCardPile(numofdecks int32) CardPile {
	var cp CardPile
	for range numofdecks {
		temp := NewDeck()
		cp.mOriginalCards = append(cp.mOriginalCards, temp.MCards...)
	}

	cp.Refresh()
	return cp
}

// Print the cards
func (c *CardPile) Print() string {
	var output strings.Builder
	for _, card := range c.MCards {
		output.WriteString(card.Print())
	}
	return output.String()
}

// Shuffle the cards
func (c *CardPile) Shuffle() {
	cards := c.MCards
	next := state
	for i := uint64(len(cards) - 1); i > 0; i-- {
		next += 0x9e3779b9
		j := rand_range(next, i+1)
		cards[i], cards[j] = cards[j], cards[i]
	}
	state = next
}

// Refresh the cardpile
func (c *CardPile) Refresh() {
	c.MCards = c.MCards[:0]
	c.MCards = append(c.MCards, c.mOriginalCards...)
}
