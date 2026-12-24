package main

import (
	"fmt"
	"os"
)

const (
	players          = 5
	maxHands         = 4
	bet              = 10
	cards            = 8 * 52
	cutCards         = 52
	cardsDealt       = 2 * (players + 1)
	maxRoundsPerShoe = (cards-cutCards)/cardsDealt + 1
	gameCount        = 64
	seedStep         = 0x9e3779b9
)

type extra struct {
	seat, score byte
}

type game struct {
	cards              [cards]byte
	used, runningCount int
	halfBet, deal      int
	strategy           *strategy
	hands              [players + 1]byte
	extras             [players * (maxHands - 1)]extra
	extraCount         int
	earnings           [players]int64
}

func splitmix32(x uint32) uint32 {
	x = (x ^ x>>16) * 0x21f0aaad
	x = (x ^ x>>15) * 0x735a2d97
	return x ^ x>>15
}

func (g *game) shuffle(seed uint32) {
	for i := 0; i < cards-1; i++ {
		seed += seedStep
		index := uint64(splitmix32(seed)) * uint64(cards-i) >> 32
		j := cards - 1 - int(index)
		g.cards[i], g.cards[j] = g.cards[j], g.cards[i]
	}
}

func (g *game) takeCard() byte {
	if g.used >= cards {
		panic("shoe exhausted")
	}
	card := g.cards[g.used]
	g.used++
	return card
}

func (g *game) drawCard(state byte) byte {
	next := g.strategy.draw[state][g.takeCard()]
	g.runningCount += int(next.countDelta)
	return next.state
}

func (g *game) splitHand(seat int) byte {
	var first byte
	rank := g.cards[g.deal+seat]
	totalHands, finished := 2, 0
	for finished < totalHands {
		card := g.takeCard()
		g.runningCount += int(hiLo[card])
		state := g.strategy.opening[rank][card].state
		if rank == ace {
			state = ace + card
			if card == ace {
				state = 12
			}
		} else if state == split {
			if totalHands < maxHands {
				totalHands++
				continue
			}
			state = g.strategy.withoutSplit[rank]
		}
		for state >= hitBase {
			state = g.drawCard(state)
		}
		if finished == 0 {
			first = state
		} else {
			g.extras[g.extraCount] = extra{byte(seat), state}
			g.extraCount++
		}
		finished++
	}
	return first
}

func (g *game) dealRound(strategies *[ranks]strategy) {
	g.halfBet = bet / 2 * max(1, g.runningCount*52/(cards-g.used)-1)
	g.deal = g.used
	g.extraCount = 0
	deal := g.cards[g.used : g.used+cardsDealt]
	g.used += cardsDealt
	upcard := deal[players]
	opening := strategies[dealer].opening[upcard][deal[cardsDealt-1]]
	g.hands[players] = opening.state
	count := g.runningCount + int(opening.countDelta)
	if opening.state == 21 {
		upcard = standAll
	}
	g.strategy = &strategies[upcard]
	for seat := range players {
		opening := g.strategy.opening[deal[seat]][deal[seat+players+1]]
		g.hands[seat] = opening.state
		count += int(opening.countDelta)
	}
	g.runningCount = count
}

func finishHands(active []*game, seat int) {
	var drawing [gameCount]*game
	unfinished := 0
	for _, g := range active {
		drawing[unfinished] = g
		if g.hands[seat] >= split {
			unfinished++
		}
	}
	for unfinished > 0 {
		drawn := drawing[:unfinished]
		unfinished = 0
		for _, g := range drawn {
			state := g.hands[seat]
			if state == split {
				state = g.splitHand(seat)
			} else {
				state = g.drawCard(state)
			}
			g.hands[seat] = state
			drawing[unfinished] = g
			if state >= hitBase {
				unfinished++
			}
		}
	}
}

func (g *game) startDealer(strategies *[ranks]strategy) {
	needed := false
	for _, score := range g.hands[:players] {
		needed = needed || score > doubledBust
	}
	for _, hand := range g.extras[:g.extraCount] {
		needed = needed || hand.score > doubledBust
	}
	if !needed {
		g.hands[players] = bust
	}
	g.strategy = &strategies[dealer]
}

func (g *game) settle(payouts *[totalCount][scoreCount]int) {
	payout := &payouts[g.hands[players]]
	for seat, score := range g.hands[:players] {
		g.earnings[seat] += int64(payout[score] * g.halfBet)
	}
	for _, hand := range g.extras[:g.extraCount] {
		g.earnings[hand.seat] += int64(payout[hand.score] * g.halfBet)
	}
}

func playShoes(tables *tables, active []*game, maxRounds int) int {
	played := 0
	for len(active) > 0 && played < maxRounds {
		played += len(active)
		for _, g := range active {
			g.dealRound(&tables.strategies)
		}
		for seat := range players {
			finishHands(active, seat)
		}
		for _, g := range active {
			g.startDealer(&tables.strategies)
		}
		finishHands(active, players)
		open := active[:0]
		for _, g := range active {
			g.settle(&tables.payouts)
			if cards-g.used >= cutCards {
				open = append(open, g)
			}
		}
		active = open
	}
	return played
}

func simulate(rounds int, seed uint32) (earnings [players]int64) {
	tables := newTables()
	var original [cards]byte
	values := [13]byte{11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10}
	for i := range cards {
		original[cards-1-i] = values[i%13]
	}
	games := new([gameCount]game)
	interval := 0
	if rounds > 1000 {
		interval = rounds / 100
	}
	played, nextProgress := 0, interval
	for played < rounds {
		count := gameCount
		if rounds-played < gameCount*maxRoundsPerShoe {
			count = 1
		}
		active := make([]*game, count)
		for i := range active {
			g := &games[i]
			g.cards = original
			g.shuffle(seed)
			seed += (cards - 1) * seedStep & 0xffffffff
			g.used, g.runningCount = 0, 0
			active[i] = g
		}
		played += playShoes(tables, active, rounds-played)
		for interval > 0 && nextProgress <= played {
			fmt.Fprintf(os.Stderr, "\tProgress: %d%%\r", int64(nextProgress)*100/int64(rounds))
			nextProgress += interval
		}
	}
	for i := range games {
		for seat, amount := range games[i].earnings {
			earnings[seat] += amount
		}
	}
	return
}
