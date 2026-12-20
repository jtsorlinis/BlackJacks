package main

import "math/bits"

const (
	players  = 5
	maxHands = 4
	bet      = 10
	cards    = 8 * 52
	cut      = 52
	ace      = 11
	ranks    = 12
	// Pad card rows to a power of two so each lookup needs only a shift.
	rowSize = 16

	// Finished hands are scores, optionally offset by doubled.
	bust       = 0
	natural    = 1
	totals     = 22
	doubled    = totals
	split      = 2 * totals
	hit        = split + 1
	doubleDown = hit + 2*totals
	states     = doubleDown + 2*totals
)

var hiLo = [ranks]int8{0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1}

type step struct {
	state byte
	count int8
}

type strategy struct {
	open    [ranks][rowSize]step
	draw    [states][rowSize]step
	noSplit [ranks]byte
}

type tables struct {
	firstDraw [states]int
	seats     [ranks]strategy
	dealer    strategy
	payout    [totals][split]int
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
	decide := func(up, total int, isSoft, initial bool, pair int) byte {
		if total > 21 {
			return bust
		}
		hand := total
		chart := hard
		if isSoft {
			hand += totals
			chart = soft
		}
		if up == 0 {
			if total >= 17 {
				return byte(total)
			}
			return byte(hit + hand)
		}
		if total == 21 && initial {
			return natural
		}
		action := chart[total*ranks+up]
		if pair != 0 && pair != 5 && pair != 10 {
			action = pairs[pair*ranks+up]
		}
		switch action {
		case 'P':
			return split
		case 'S':
			return byte(total)
		case 'D':
			if initial {
				return byte(doubleDown + hand)
			}
			if isSoft && total == 18 {
				return 18
			}
		}
		return byte(hit + hand)
	}
	t := new(tables)
	// Only hits and doubles consume the card at the top of the shoe.
	for state := hit; state < states; state++ {
		t.firstDraw[state] = 1
	}
	for up := 0; up <= ace; up++ {
		if up == 1 {
			continue
		}
		s := &t.seats[up]
		if up == 0 {
			s = &t.dealer
		}
		for a := 2; a <= ace; a++ {
			for b := 2; b <= ace; b++ {
				total, isSoft := addCard(a, a == ace, b)
				pair := 0
				if a == b {
					pair = a
				}
				state := decide(up, total, isSoft, true, pair)
				s.open[a][b] = step{state, hiLo[a] + hiLo[b]}
				if state == split && a != ace {
					s.noSplit[a] = decide(up, total, isSoft, true, 0)
				}
			}
		}
		for state := range states {
			for c := 2; c <= ace; c++ {
				if state < hit {
					// Peeking at the next card leaves a finished hand unchanged.
					s.draw[state][c] = step{byte(state), 0}
					continue
				}
				hand := (state - hit) % (2 * totals)
				total, isSoft := addCard(hand%totals, hand >= totals, c)
				var next byte
				if state >= doubleDown {
					if total > 21 {
						total = bust
					}
					next = byte(doubled + total)
				} else {
					next = decide(up, total, isSoft, false, 0)
				}
				s.draw[state][c] = step{next, hiLo[c]}
			}
		}
	}
	for d := range totals {
		for p := range split {
			total, stake := p%totals, 2
			if p >= doubled {
				stake = 4
			}
			switch {
			case p == natural:
				t.payout[d][p] = 3
			case total == bust || total < d:
				t.payout[d][p] = -stake
			case total > d:
				t.payout[d][p] = stake
			}
		}
	}
	return t
}

type shoe struct {
	cards       [cards + 1]byte
	used, count int
}

// Wyrand with multiply-high range reduction.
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
		// Only the tiny biased tail needs a division or another sample.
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

func (s *shoe) take() byte {
	if s.used >= cards {
		panic("shoe exhausted")
	}
	c := s.cards[s.used]
	s.used++
	return c
}

func (s *shoe) finish(t *strategy, state byte) byte {
	for state >= hit {
		next := t.draw[state][s.take()]
		s.count += int(next.count)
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
	n     int
}

func (s *shoe) splitHand(t *strategy, rank byte, seat int, extras *extraHands) byte {
	var first byte
	hands := 2
	for i := 0; i < hands; i++ {
		c := s.take()
		s.count += int(hiLo[c])
		state := t.open[rank][c].state
		if rank == ace {
			state = ace + c
			if c == ace {
				state = 12
			}
		} else if state == split {
			if hands < maxHands {
				hands++
				i--
				continue
			}
			state = t.noSplit[rank]
		}
		score := s.finish(t, state)
		if i == 0 {
			first = score
		} else {
			extras.hands[extras.n] = extra{seat, score}
			extras.n++
		}
	}
	return first
}

func (s *shoe) round(t *tables, earnings *[players]int64) {
	halfBet := bet / 2 * max(1, s.count*52/(cards-s.used)-1)
	deal := s.cards[s.used : s.used+2*(players+1)]
	s.used += len(deal)
	up := deal[players]
	strategy := &t.seats[up]
	house := t.dealer.open[up][deal[len(deal)-1]]
	s.count += int(house.count)
	if house.state == 21 {
		for i := range players {
			open := strategy.open[deal[i]][deal[i+players+1]]
			s.count += int(open.count)
			if open.state != natural {
				earnings[i] -= int64(2 * halfBet)
			}
		}
		return
	}
	var scores [players]byte
	var extras extraHands
	active := false
	for i := range players {
		a, b := deal[i], deal[i+players+1]
		open := strategy.open[a][b]
		next := strategy.draw[open.state][s.cards[s.used]]
		s.used += t.firstDraw[open.state]
		if s.used > cards {
			panic("shoe exhausted")
		}
		s.count += int(open.count + next.count)
		state := next.state
		// Scores below split are final after the first draw or peek.
		if state >= split {
			if state == split {
				state = s.splitHand(strategy, a, i, &extras)
			} else {
				state = s.finish(strategy, state)
			}
		}
		scores[i] = state
		active = active || (state > natural && state != doubled)
	}
	for _, x := range extras.hands[:extras.n] {
		active = active || (x.score > natural && x.score != doubled)
	}
	d := byte(bust)
	if active {
		d = s.finish(&t.dealer, house.state)
	}
	pay := &t.payout[d]
	for i, score := range scores {
		earnings[i] += int64(pay[score] * halfBet)
	}
	for _, x := range extras.hands[:extras.n] {
		earnings[x.seat] += int64(pay[x.score] * halfBet)
	}
}

func simulate(rounds int, seed uint64) (earnings [players]int64) {
	t := newTables()
	var original shoe
	ranks := [13]byte{11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10}
	for i := range cards {
		original.cards[cards-1-i] = ranks[i%13]
	}
	original.cards[cards] = 10
	for rounds > 0 {
		s := original
		s.shuffle(&seed)
		for rounds > 0 && cards-s.used >= cut {
			s.round(t, &earnings)
			rounds--
		}
	}
	return
}
