from strategies import STRAT_HARD, STRAT_SOFT, STRAT_SPLIT, array_to_dict

ACE, RANKS, STRIDE = 11, 12, 16
HI_LO = (0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1)

BUST, NATURAL, TOTAL_COUNT = 0, 1, 22
DOUBLED_OFFSET, SCORE_COUNT = TOTAL_COUNT, 2 * TOTAL_COUNT
SPLIT = SCORE_COUNT
HIT_BASE = SPLIT + 1
DOUBLE_DOWN_BASE = HIT_BASE + 2 * TOTAL_COUNT
STATE_COUNT = DOUBLE_DOWN_BASE + 2 * TOTAL_COUNT


def add_card(total, soft, card):
    if card == ACE and (soft or total >= 11):
        card = 1
    soft = soft or card == ACE
    total += card
    return (total - 10, False) if total > 21 and soft else (total, soft)


def decide(charts, upcard, total, soft, is_opening, pair=0):
    if total > 21:
        return BUST
    hand_index = TOTAL_COUNT * soft + total
    if upcard == 0:
        return total if total >= 17 else HIT_BASE + hand_index
    if total == 21:
        return NATURAL if is_opening else 21
    hard_chart, soft_chart, pairs = charts
    if pair not in (0, 5, 10):
        action = pairs[pair * RANKS + upcard]
    else:
        action = (soft_chart if soft else hard_chart)[total * RANKS + upcard]
    if action == "S":
        return total
    if action == "P":
        return SPLIT
    if action == "D":
        if is_opening:
            return DOUBLE_DOWN_BASE + hand_index
        if soft and total == 18:
            return 18
    return HIT_BASE + hand_index


def make_strategy(charts, upcard):
    draw = [[None] * STRIDE for _ in range(STATE_COUNT)]
    for state, row in enumerate(draw):
        for card in range(2, ACE + 1):
            if state < HIT_BASE:
                row[card] = state, 0
                continue
            hand_index = (state - HIT_BASE) % (2 * TOTAL_COUNT)
            total, soft = add_card(hand_index % TOTAL_COUNT, hand_index >= TOTAL_COUNT, card)
            if state >= DOUBLE_DOWN_BASE:
                score = DOUBLED_OFFSET + (BUST if total > 21 else total)
            else:
                score = decide(charts, upcard, total, soft, False)
            row[card] = score, HI_LO[card]

    opening = [[None] * STRIDE for _ in range(RANKS)]
    without_split = [0] * RANKS
    for first in range(2, ACE + 1):
        for second in range(2, ACE + 1):
            total, soft = add_card(first, first == ACE, second)
            state = decide(charts, upcard, total, soft, True, first if first == second else 0)
            count_delta = HI_LO[first] + HI_LO[second]
            cards_drawn = int(state >= HIT_BASE)
            opening[first][second] = state, count_delta, draw[state], cards_drawn
            if state == SPLIT and first != ACE:
                without_split[first] = decide(charts, upcard, total, soft, True)
    return opening, draw, without_split


def payout(dealer, score):
    if score == NATURAL:
        return 3
    total = score % TOTAL_COUNT
    stake = 4 if score >= DOUBLED_OFFSET else 2
    if total == BUST or total < dealer:
        return -stake
    return stake if total > dealer else 0


def build_tables():
    charts = tuple(map(array_to_dict, (STRAT_HARD, STRAT_SOFT, STRAT_SPLIT)))
    strategies = [make_strategy(charts, upcard) for upcard in range(RANKS)]
    payouts = [
        [payout(dealer_total, score) for score in range(SCORE_COUNT)]
        for dealer_total in range(TOTAL_COUNT)
    ]
    return strategies, payouts
