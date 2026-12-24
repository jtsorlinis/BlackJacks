import sys

from tables import (
    ACE, BUST, DEALER, DOUBLED_BUST, HI_LO, HIT_BASE, SPLIT, STAND_ALL, build_tables,
)

PLAYERS, MAX_HANDS, BET = 5, 4, 10
CARDS, CUT_CARDS = 8 * 52, 52
SWAPS, SEED_STEP, MASK = CARDS - 1, 0x9e3779b9, 0xffffffff
ORIGINAL = [ACE, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10] * (CARDS // 13)


def random_numbers(seed):
    numbers = [0] * SWAPS
    for i in range(SWAPS):
        seed = (seed + SEED_STEP) & MASK
        t = ((seed ^ (seed >> 16)) * 0x21f0aaad) & MASK
        t = ((t ^ (t >> 15)) * 0x735a2d97) & MASK
        numbers[i] = t ^ (t >> 15)
    return numbers


def pack(numbers):
    return sum(number << 64 * i for i, number in enumerate(numbers))


ONES, MASKS = pack([1] * SWAPS), pack([MASK] * SWAPS)
STEPS = pack([(i + 1) * SEED_STEP & MASK for i in range(SWAPS)])


def packed_random_numbers(seed):
    t = (seed * ONES + STEPS) & MASKS
    t = ((t ^ ((t >> 16) & MASKS)) * 0x21f0aaad) & MASKS
    t = ((t ^ ((t >> 15) & MASKS)) * 0x735a2d97) & MASKS
    t ^= (t >> 15) & MASKS
    return memoryview(t.to_bytes(8 * SWAPS, "little")).cast("Q")


if sys.implementation.name == "cpython":
    random_numbers = packed_random_numbers


def shuffle(seed):
    cards = ORIGINAL[:]
    i = CARDS - 1
    for random in random_numbers(seed):
        j = (random * (i + 1)) >> 32
        cards[i], cards[j] = cards[j], cards[i]
        i -= 1
    cards.reverse()
    return cards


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


def simulate(rounds, seed):
    strategies, payouts = build_tables()
    dealer_opening, dealer_draw, _ = strategies[DEALER]
    earnings = [0] * PLAYERS
    scores = [0] * PLAYERS
    extras = []
    seats = range(PLAYERS)

    interval = rounds // 100 if rounds > 1000 else 0
    played, next_progress = 0, interval
    while played < rounds:
        cards = shuffle(seed)
        seed = (seed + SWAPS * SEED_STEP) & MASK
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
            first_deal = used
            second_deal = first_deal + PLAYERS + 1
            used = second_deal + PLAYERS + 1

            upcard = cards[first_deal + PLAYERS]
            dealer, count_delta = dealer_opening[upcard][cards[second_deal + PLAYERS]]
            running_count += count_delta
            strategy = strategies[STAND_ALL if dealer == 21 else upcard]
            opening, draw, _ = strategy
            extras.clear()
            for seat in seats:
                rank = cards[first_deal + seat]
                state, count_delta = opening[rank][cards[second_deal + seat]]
                running_count += count_delta
                if state == SPLIT:
                    state, used, running_count = split_hand(
                        strategy, rank, seat, cards, used, running_count, extras
                    )
                while state >= HIT_BASE:
                    state, count_delta = draw[state][cards[used]]
                    used += 1
                    running_count += count_delta
                scores[seat] = state

            needed = False
            for score in scores:
                needed = needed or score > DOUBLED_BUST
            for _, score in extras:
                needed = needed or score > DOUBLED_BUST
            if not needed:
                dealer = BUST
            while dealer >= HIT_BASE:
                dealer, count_delta = dealer_draw[dealer][cards[used]]
                used += 1
                running_count += count_delta

            payout = payouts[dealer]
            for seat in seats:
                earnings[seat] += payout[scores[seat]] * half_bet
            for seat, score in extras:
                earnings[seat] += payout[score] * half_bet
    return earnings
