Hand-written arm64 assembly for Apple silicon.

To run:

```
xmake r
```

Or `build/bin/AsmBlackJack [rounds [seed]]`. The same seed gives the same results as the other ports. There is no verbose mode.

## How it works

It plays the same shoes, in the same order, with the same rules as the other ports, on one thread. The data layout is different: 128 tables play side by side, each from its own shoe. A vector register holds one byte from each of 16 tables, so one instruction updates 16 hands and there is no branch to mispredict on whether a hand hits, stands, doubles or busts.

| File | Contents |
| --- | --- |
| `layout.inc` | Sizes, and the offsets of each field in a group of 16 tables |
| `strategies.s` | Basic strategy as limits and bit sets per dealer card, and the next-state table the assembler works out from them |
| `shuffle.s` | Shuffles four shoes at once |
| `table.s` | Deals, plays, settles and moves on to the next round |
| `main.s` | Arguments, replacing finished shoes, stopping on the exact round, and printing |

- **Shuffle:** the random numbers are computed eight per shoe at a time, three batches ahead of the swaps that use them. Only the first 392 cards are shuffled up front. The rare round that needs more finishes the shuffle first.
- **Drawing:** a hand that keeps drawing takes consecutive cards, so its next three cards are fetched before it is known whether it needs them.
- **Splits and long hands:** these leave the vector code and are finished one table at a time with the next-state table.
- **Two halves:** the tables are played as two groups of 64 that take turns, so the list of hands to finish is ready before it is needed.
- **Last rounds:** near the end, a batch of 128 shoes is played once to count its rounds. If that passes the requested total, it is replayed with a limit on each shoe.

## Reading the code

Start with `layout.inc`, then `_play_round` in `table.s`, which runs one round from top to bottom. The macros it uses are defined above it.

Registers are named with `.req`. In `table.s`, `vector total, 6` names `v6` as `total` for arithmetic and `q_total` for loads and stores. Each seat has its own copy of the `play_seat` macro. Numbered registers are left where the number matters, such as the cards being dealt in `v0` to `v15`.
