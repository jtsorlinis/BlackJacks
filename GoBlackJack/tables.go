package main

import "cmp"

const (
	standAll = 0
	dealer   = 1
	ace      = 11
	ranks    = 12
	rowSize  = 16

	bust           = 0
	natural        = 1
	doubledBust    = 2
	totalCount     = 22
	doubledOffset  = totalCount
	scoreCount     = 2 * totalCount
	split          = scoreCount
	hitBase        = split + 1
	doubleDownBase = hitBase + 2*totalCount
	stateCount     = doubleDownBase + 2*totalCount
)

var hiLo = [ranks]int8{0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1}

type step struct {
	state      byte
	countDelta int8
}

type strategy struct {
	opening      [ranks][rowSize]step
	draw         [stateCount][rowSize]step
	withoutSplit [ranks]byte
}

type tables struct {
	strategies [ranks]strategy
	payouts    [totalCount][scoreCount]int
}

func addCard(total int, soft bool, card int) (int, bool) {
	if card == ace && (soft || total >= 11) {
		card = 1
	}
	soft = soft || card == ace
	total += card
	if total > 21 && soft {
		return total - 10, false
	}
	return total, soft
}

func newTables() *tables {
	hard, soft, pairs := array2dToMap(stratHard), array2dToMap(stratSoft), array2dToMap(stratSplit)
	decide := func(upcard, total int, isSoft, isOpening bool, pair int) byte {
		if total > 21 {
			return bust
		}
		handIndex := total
		chart := hard
		if isSoft {
			handIndex += totalCount
			chart = soft
		}
		if upcard == standAll {
			return byte(total)
		}
		if upcard == dealer {
			if total >= 17 {
				return byte(total)
			}
			return byte(hitBase + handIndex)
		}
		if total == 21 {
			if isOpening {
				return natural
			}
			return 21
		}
		action := chart[total*ranks+upcard]
		if pair != 0 && pair != 5 && pair != 10 {
			action = pairs[pair*ranks+upcard]
		}
		switch action {
		case 'P':
			return split
		case 'S':
			return byte(total)
		case 'D':
			if isOpening {
				return byte(doubleDownBase + handIndex)
			}
			if isSoft && total == 18 {
				return 18
			}
		}
		return byte(hitBase + handIndex)
	}
	result := new(tables)
	for upcard := range ranks {
		strategy := &result.strategies[upcard]
		for first := 2; first <= ace; first++ {
			for second := 2; second <= ace; second++ {
				total, isSoft := addCard(first, first == ace, second)
				pair := 0
				if first == second {
					pair = first
				}
				state := decide(upcard, total, isSoft, true, pair)
				strategy.opening[first][second] = step{state, hiLo[first] + hiLo[second]}
				if state == split && first != ace {
					strategy.withoutSplit[first] = decide(upcard, total, isSoft, true, 0)
				}
			}
		}
		for state := hitBase; state < stateCount; state++ {
			for card := 2; card <= ace; card++ {
				handIndex := (state - hitBase) % (2 * totalCount)
				total, isSoft := addCard(handIndex%totalCount, handIndex >= totalCount, card)
				var next byte
				if state >= doubleDownBase {
					next = byte(doubledOffset + total)
					if total > 21 {
						next = doubledBust
					}
				} else {
					next = decide(upcard, total, isSoft, false, 0)
				}
				strategy.draw[state][card] = step{next, hiLo[card]}
			}
		}
	}
	for dealerTotal := range totalCount {
		payout := &result.payouts[dealerTotal]
		for total := range totalCount {
			outcome := cmp.Compare(total, dealerTotal)
			payout[total] = 2 * outcome
			payout[doubledOffset+total] = 4 * outcome
		}
		payout[bust] = -2
		payout[natural] = 3
		payout[doubledBust] = -4
	}
	return result
}
