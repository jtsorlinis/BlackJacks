package main

const (
	ace     = 11
	ranks   = 12
	rowSize = 16

	bust           = 0
	natural        = 1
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
	firstDraw [stateCount]int
	byUpcard  [ranks]strategy
	dealer    strategy
	payout    [totalCount][scoreCount]int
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
		if upcard == 0 {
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
	for state := hitBase; state < stateCount; state++ {
		result.firstDraw[state] = 1
	}
	for upcard := 0; upcard <= ace; upcard++ {
		if upcard == 1 {
			continue
		}
		strategy := &result.byUpcard[upcard]
		if upcard == 0 {
			strategy = &result.dealer
		}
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
		for state := range stateCount {
			for card := 2; card <= ace; card++ {
				if state < hitBase {
					strategy.draw[state][card] = step{byte(state), 0}
					continue
				}
				handIndex := (state - hitBase) % (2 * totalCount)
				total, isSoft := addCard(handIndex%totalCount, handIndex >= totalCount, card)
				var next byte
				if state >= doubleDownBase {
					if total > 21 {
						total = bust
					}
					next = byte(doubledOffset + total)
				} else {
					next = decide(upcard, total, isSoft, false, 0)
				}
				strategy.draw[state][card] = step{next, hiLo[card]}
			}
		}
	}
	for dealerTotal := range totalCount {
		for score := range scoreCount {
			total, stake := score%totalCount, 2
			if score >= doubledOffset {
				stake = 4
			}
			switch {
			case score == natural:
				result.payout[dealerTotal][score] = 3
			case total == bust || total < dealerTotal:
				result.payout[dealerTotal][score] = -stake
			case total > dealerTotal:
				result.payout[dealerTotal][score] = stake
			}
		}
	}
	return result
}
