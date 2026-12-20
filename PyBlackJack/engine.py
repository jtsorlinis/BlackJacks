import sys
from random import getrandbits

from strategies import STRAT_HARD, STRAT_SOFT, STRAT_SPLIT, array_to_dict

PLAYERS, MAX_HANDS, BET = 5, 4, 10
CARDS, CUT = 8 * 52, 52
ACE, RANKS, STRIDE = 11, 12, 16
HI_LO = (0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1)
ORIGINAL = [ACE, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10] * (CARDS // 13)

BUST, NATURAL, TOTALS = 0, 1, 22
DOUBLED, SPLIT = TOTALS, 2 * TOTALS
HIT = SPLIT + 1
DOUBLE_DOWN = HIT + 2 * TOTALS
STATES = DOUBLE_DOWN + 2 * TOTALS

HARD, SOFT, PAIRS = map(array_to_dict, (STRAT_HARD, STRAT_SOFT, STRAT_SPLIT))


def add_card(total, soft, card):
    if card == ACE and (soft or total >= 11):
        card = 1
    soft = soft or card == ACE
    total += card
    return (total - 10, False) if total > 21 and soft else (total, soft)


def decide(up, total, soft, initial, pair=0):
    if total > 21:
        return BUST
    hand = TOTALS * soft + total
    if up == 0:
        return total if total >= 17 else HIT + hand
    if total == 21:
        return NATURAL if initial else 21
    if pair not in (0, 5, 10):
        action = PAIRS[pair * RANKS + up]
    else:
        action = (SOFT if soft else HARD)[total * RANKS + up]
    if action == "S":
        return total
    if action == "P":
        return SPLIT
    if action == "D":
        if initial:
            return DOUBLE_DOWN + hand
        if soft and total == 18:
            return 18
    return HIT + hand


def make_strategy(up):
    draw = [[None] * STRIDE for _ in range(STATES)]
    for state, row in enumerate(draw):
        for card in range(2, ACE + 1):
            if state < HIT:
                row[card] = state, 0
                continue
            hand = (state - HIT) % (2 * TOTALS)
            total, soft = add_card(hand % TOTALS, hand >= TOTALS, card)
            if state >= DOUBLE_DOWN:
                score = DOUBLED + (BUST if total > 21 else total)
            else:
                score = decide(up, total, soft, False)
            row[card] = score, HI_LO[card]

    opening = [[None] * STRIDE for _ in range(RANKS)]
    no_split = [0] * RANKS
    for a in range(2, ACE + 1):
        for b in range(2, ACE + 1):
            total, soft = add_card(a, a == ACE, b)
            state = decide(up, total, soft, True, a if a == b else 0)
            opening[a][b] = state, HI_LO[a] + HI_LO[b]
            if state == SPLIT and a != ACE:
                no_split[a] = decide(up, total, soft, True)
    return opening, draw, no_split


def payout(dealer, score):
    if score == NATURAL:
        return 3
    total = score % TOTALS
    stake = 4 if score >= DOUBLED else 2
    if total == BUST or total < dealer:
        return -stake
    return stake if total > dealer else 0


STRATEGIES = [make_strategy(up) for up in range(RANKS)]
PAYOUT = [[payout(d, p) for p in range(SPLIT)] for d in range(TOTALS)]
SHUFFLE = [(i, (i + 1).bit_length()) for i in range(CARDS - 1, 0, -1)]


def seeded_shuffle(cards, seed):
    mask = (1 << 64) - 1
    for i in range(CARDS - 1, 0, -1):
        n = i + 1
        while True:
            seed = (seed + 0xa0761d6478bd642f) & mask
            x = seed * (seed ^ 0xe7037ed1a0b428db)
            scaled = ((x >> 64) ^ (x & mask)) * n
            low = scaled & mask
            if low >= n or low >= (1 << 64) % n:
                break
        j = scaled >> 64
        cards[i], cards[j] = cards[j], cards[i]
    return seed


def shuffle(cards, seed):
    cards[:] = ORIGINAL
    if seed is None:
        for i, bits in SHUFFLE:
            j = getrandbits(bits)
            while j > i:
                j = getrandbits(bits)
            cards[i], cards[j] = cards[j], cards[i]
    else:
        seed = seeded_shuffle(cards, seed)
    cards.reverse()
    cards.append(10)
    return seed


def finish(draw, state, cards, used, count):
    while state >= HIT:
        state, delta = draw[state][cards[used]]
        used += 1
        count += delta
    return state, used, count


def split_hand(strategy, rank, seat, cards, used, count, extras):
    opening, draw, no_split = strategy
    total_hands, finished = 2, 0
    while finished < total_hands:
        card = cards[used]
        used += 1
        count += HI_LO[card]
        state = opening[rank][card][0]
        if rank == ACE:
            state = 12 if card == ACE else ACE + card
        elif state == SPLIT:
            if total_hands < MAX_HANDS:
                total_hands += 1
                continue
            state = no_split[rank]
        state, used, count = finish(draw, state, cards, used, count)
        if finished == 0:
            first = state
        else:
            extras.append((seat, state))
        finished += 1
    return first, used, count


def needs_dealer(score):
    return score > NATURAL and score != DOUBLED


def simulate(rounds, seed=None):
    earnings = [0] * PLAYERS
    scores = [0] * PLAYERS
    extras = []
    seats = range(PLAYERS)
    dealer_open, dealer_draw, _ = STRATEGIES[0]
    cards = []

    interval = rounds // 100 if rounds > 1000 else 0
    played, next_progress = 0, interval
    while played < rounds:
        seed = shuffle(cards, seed)
        used = count = 0
        while played < rounds and CARDS - used >= CUT:
            played += 1
            if played == next_progress:
                print(
                    f"\tProgress: {played * 100 // rounds}%",
                    end="\r", file=sys.stderr, flush=True,
                )
                next_progress += interval
            half_bet = BET // 2 * max(1, count * 52 // (CARDS - used) - 1)
            start = used
            second = start + PLAYERS + 1
            used = second + PLAYERS + 1
            up = cards[start + PLAYERS]
            strategy = STRATEGIES[up]
            opening, draw, _ = strategy
            dealer, delta = dealer_open[up][cards[used - 1]]
            count += delta
            if dealer == 21:
                for i in seats:
                    state, delta = opening[cards[start + i]][cards[second + i]]
                    count += delta
                    if state != NATURAL:
                        earnings[i] -= 2 * half_bet
                continue

            active = False
            extras.clear()
            for i in seats:
                rank = cards[start + i]
                initial, delta = opening[rank][cards[second + i]]
                state, change = draw[initial][cards[used]]
                used += initial >= HIT
                count += delta + change
                if state == SPLIT:
                    state, used, count = split_hand(
                        strategy, rank, i, cards, used, count, extras
                    )
                elif state >= HIT:
                    state, used, count = finish(draw, state, cards, used, count)
                scores[i] = state
                active = active or needs_dealer(state)
            for _, score in extras:
                active = active or needs_dealer(score)
            if not active:
                dealer = BUST
            elif dealer >= HIT:
                dealer, used, count = finish(dealer_draw, dealer, cards, used, count)
            if used > CARDS:
                raise RuntimeError("Shoe exhausted")
            pay = PAYOUT[dealer]
            for i in seats:
                earnings[i] += pay[scores[i]] * half_bet
            for seat, score in extras:
                earnings[seat] += pay[score] * half_bet
    return earnings
