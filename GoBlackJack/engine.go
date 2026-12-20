package main

import (
	"fmt"
	"math/bits"
	"os"
)

const (
	players  = 5
	maxHands = 4
	bet      = 10
	cards    = 8 * 52
	cutCards = 52
)

type shoe struct {
	cards              [cards + 1]byte
	used, runningCount int
}

func sample(x, n uint64) (uint64, uint64) {
	hi, lo := bits.Mul64(x, x^0xe7037ed1a0b428db)
	return bits.Mul64(hi^lo, n)
}

func (s *shoe) shuffle(seed *uint64) {
	const increment = 0xa0761d6478bd642f
	x := *seed
	for i := 0; i < cards-1; i++ {
		n := uint64(cards - i)
		x += increment
		index, low := sample(x, n)
		if low < n {
			threshold := -n % n
			for low < threshold {
				x += increment
				index, low = sample(x, n)
			}
		}
		j := cards - 1 - int(index)
		s.cards[i], s.cards[j] = s.cards[j], s.cards[i]
	}
	*seed = x
}

func (s *shoe) takeCard() byte {
	if s.used >= cards {
		panic("shoe exhausted")
	}
	card := s.cards[s.used]
	s.used++
	return card
}

func (s *shoe) finishHand(strategy *strategy, state byte) byte {
	for state >= hitBase {
		next := strategy.draw[state][s.takeCard()]
		s.runningCount += int(next.countDelta)
		state = next.state
	}
	return state
}

type extra struct {
	seat  int
	score byte
}

type extraHands struct {
	hands [players * (maxHands - 1)]extra
	count int
}

func (s *shoe) splitHand(strategy *strategy, rank byte, seat int, extras *extraHands) byte {
	var first byte
	totalHands, finished := 2, 0
	for finished < totalHands {
		card := s.takeCard()
		s.runningCount += int(hiLo[card])
		state := strategy.opening[rank][card].state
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
			state = strategy.withoutSplit[rank]
		}
		score := s.finishHand(strategy, state)
		if finished == 0 {
			first = score
		} else {
			extras.hands[extras.count] = extra{seat, score}
			extras.count++
		}
		finished++
	}
	return first
}

func needsDealer(score byte) bool {
	return score > natural && score != doubledOffset
}

func (s *shoe) playRound(lookup *tables, earnings *[players]int64) {
	halfBet := bet / 2 * max(1, s.runningCount*52/(cards-s.used)-1)
	deal := s.cards[s.used : s.used+2*(players+1)]
	s.used += len(deal)
	upcard := deal[players]
	strategy := &lookup.byUpcard[upcard]
	dealerOpening := lookup.dealer.opening[upcard][deal[len(deal)-1]]
	s.runningCount += int(dealerOpening.countDelta)
	if dealerOpening.state == 21 {
		for i := range players {
			opening := strategy.opening[deal[i]][deal[i+players+1]]
			s.runningCount += int(opening.countDelta)
			if opening.state != natural {
				earnings[i] -= int64(2 * halfBet)
			}
		}
		return
	}
	var scores [players]byte
	var extras extraHands
	dealerNeeded := false
	for i := range players {
		first, second := deal[i], deal[i+players+1]
		opening := strategy.opening[first][second]
		next := strategy.draw[opening.state][s.cards[s.used]]
		s.used += lookup.firstDraw[opening.state]
		if s.used > cards {
			panic("shoe exhausted")
		}
		s.runningCount += int(opening.countDelta + next.countDelta)
		state := next.state
		if state >= split {
			if state == split {
				state = s.splitHand(strategy, first, i, &extras)
			} else {
				state = s.finishHand(strategy, state)
			}
		}
		scores[i] = state
		dealerNeeded = dealerNeeded || needsDealer(state)
	}
	for _, hand := range extras.hands[:extras.count] {
		dealerNeeded = dealerNeeded || needsDealer(hand.score)
	}
	dealerTotal := byte(bust)
	if dealerNeeded {
		dealerTotal = s.finishHand(&lookup.dealer, dealerOpening.state)
	}
	payoutRow := &lookup.payout[dealerTotal]
	for i, score := range scores {
		earnings[i] += int64(payoutRow[score] * halfBet)
	}
	for _, hand := range extras.hands[:extras.count] {
		earnings[hand.seat] += int64(payoutRow[hand.score] * halfBet)
	}
}

func simulate(rounds int, seed uint64) (earnings [players]int64) {
	lookup := newTables()
	var original shoe
	ranks := [13]byte{11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10}
	for i := range cards {
		original.cards[cards-1-i] = ranks[i%13]
	}
	original.cards[cards] = 10
	interval := 0
	if rounds > 1000 {
		interval = rounds / 100
	}
	played, nextProgress := 0, interval
	for played < rounds {
		s := original
		s.shuffle(&seed)
		for played < rounds && cards-s.used >= cutCards {
			played++
			if played == nextProgress {
				fmt.Fprintf(os.Stderr, "\tProgress: %d%%\r", int64(played)*100/int64(rounds))
				nextProgress += interval
			}
			s.playRound(lookup, &earnings)
		}
	}
	return
}
