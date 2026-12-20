import sys
from random import getrandbits

from tables import (
    ACE, BUST, DOUBLED_OFFSET, HI_LO, HIT_BASE, NATURAL, SPLIT, build_tables,
)

PLAYERS, MAX_HANDS, BET = 5, 4, 10
CARDS, CUT_CARDS = 8 * 52, 52
ORIGINAL = [ACE, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10] * (CARDS // 13)

SHUFFLE_STEPS = [(i, (i + 1).bit_length()) for i in range(CARDS - 1, 0, -1)]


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
        for i, bits in SHUFFLE_STEPS:
            j = getrandbits(bits)
            while j > i:
                j = getrandbits(bits)
            cards[i], cards[j] = cards[j], cards[i]
    else:
        seed = seeded_shuffle(cards, seed)
    cards.reverse()
    cards.append(10)
    return seed


def split_hand(strategy, rank, seat, cards, used, running_count, extras):
    opening, draw, without_split = strategy
    total_hands, finished = 2, 0
    while finished < total_hands:
        card = cards[used]
        used += 1
        running_count += HI_LO[card]
        state = opening[rank][card][0]
        if rank == ACE:
            state = 12 if card == ACE else ACE + card
        elif state == SPLIT:
            if total_hands < MAX_HANDS:
                total_hands += 1
                continue
            state = without_split[rank]
        while state >= HIT_BASE:
            state, count_delta = draw[state][cards[used]]
            used += 1
            running_count += count_delta
        if finished == 0:
            first = state
        else:
            extras.append((seat, state))
        finished += 1
    return first, used, running_count


def needs_dealer(score):
    return score > NATURAL and score != DOUBLED_OFFSET


def simulate(rounds, seed=None):
    strategies, payouts = build_tables()
    earnings = [0] * PLAYERS
    scores = [0] * PLAYERS
    extras = []
    seats = range(PLAYERS)
    dealer_opening, dealer_draw, _ = strategies[0]
    cards = []

    interval = rounds // 100 if rounds > 1000 else 0
    played, next_progress = 0, interval
    while played < rounds:
        seed = shuffle(cards, seed)
        used = running_count = 0
        while played < rounds and CARDS - used >= CUT_CARDS:
            played += 1
            if played == next_progress:
                print(
                    f"\tProgress: {played * 100 // rounds}%",
                    end="\r", file=sys.stderr, flush=True,
                )
                next_progress += interval
            true_count = int(running_count * 52 / (CARDS - used))
            half_bet = BET // 2 * max(1, true_count - 1)
            start = used
            second_deal = start + PLAYERS + 1
            used = second_deal + PLAYERS + 1
            upcard = cards[start + PLAYERS]
            strategy = strategies[upcard]
            opening, draw, _ = strategy
            dealer, count_delta, _, _ = dealer_opening[upcard][cards[used - 1]]
            running_count += count_delta
            if dealer == 21:
                for i in seats:
                    state, count_delta, _, _ = opening[cards[start + i]][cards[second_deal + i]]
                    running_count += count_delta
                    if state != NATURAL:
                        earnings[i] -= 2 * half_bet
                continue

            dealer_needed = False
            extras.clear()
            for i in seats:
                rank = cards[start + i]
                second = cards[second_deal + i]
                _, count_delta, first_draw, cards_drawn = opening[rank][second]
                state, draw_delta = first_draw[cards[used]]
                used += cards_drawn
                running_count += count_delta + draw_delta
                if state == SPLIT:
                    state, used, running_count = split_hand(
                        strategy, rank, i, cards, used, running_count, extras
                    )
                while state >= HIT_BASE:
                    state, count_delta = draw[state][cards[used]]
                    used += 1
                    running_count += count_delta
                scores[i] = state
                dealer_needed = dealer_needed or needs_dealer(state)
            for _, score in extras:
                dealer_needed = dealer_needed or needs_dealer(score)
            if not dealer_needed:
                dealer = BUST
            while dealer >= HIT_BASE:
                dealer, count_delta = dealer_draw[dealer][cards[used]]
                used += 1
                running_count += count_delta
            if used > CARDS:
                raise RuntimeError("Shoe exhausted")
            payout_row = payouts[dealer]
            for i in seats:
                earnings[i] += payout_row[scores[i]] * half_bet
            for seat, score in extras:
                earnings[seat] += payout_row[score] * half_bet
    return earnings
