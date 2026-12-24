# BlackJack Benchmarks/Simulators

Eight single-threaded simulators play five seats against the dealer with an
eight-deck shoe, a 52-card cut, basic strategy and Hi-Lo betting. A round
includes all five seats and any splits. The base bet is 10. Each return is
net earnings divided by the number of rounds times the base bet.

Each port builds lookup tables from its strategy charts. An opening pair of
cards and the dealer's upcard select the first action. A draw updates the hand
state and running count together. Finished hands use a payout table in units
of half a bet, including the 3-to-2 natural payout. The casino balance is the
negative sum of the five player balances.

## Playing games side by side

A modern CPU guesses which way each branch goes and loses time when it guesses
wrong. Whether a hand draws another card is close to a coin toss, so playing
one table from start to finish wastes much of the run on wrong guesses.

Every port except Python therefore plays 64 separate games at once, on a
single thread. Each game has its own shoe, count and earnings. All the games
take the same step before any of them moves on.

1. `deal` gives every game its twelve cards and looks up the opening hands.
2. `finish_hands` plays one seat in every game. It lists the games whose hand
   needs a card, draws one card for each, and keeps only the unfinished hands
   on the list. It repeats until the list is empty.
3. `start_dealer` skips the dealer's turn when no hand depends on it. The
   dealer's hand then goes through `finish_hands` like any other.
4. `settle` pays the hands. Games that reached the cut card drop out.

Adding a game to the list always writes it, then moves the end of the list
only if the hand is unfinished. That step has no branch to guess.

The results are the same as playing one shoe after another. The random number
state is a counter, so each shoe's starting seed is known in advance. When
too few rounds remain to fill 64 shoes, the games finish one shoe at a time
and stop at the exact round.

## Run

Each executable accepts `[rounds [seed]]`. The default is 1,000,000 rounds.
Supply a positive round count up to 2,147,483,647 and an optional unsigned
32-bit decimal seed. Use digits only for both arguments.
For example, these runs play identical deals.

```sh
(cd CBlackJack && xmake r CBlackJack 1000000 42)
(cd RustBlackJack && cargo run --release -- 1000000 42)
node TSBlackJack/. 1000000 42
python3 PyBlackJack/main.py 1000000 42
```

All languages use the same splitmix32 stream and Fisher–Yates shuffle.
Without a seed, they start from the clock.

The printed time includes building the lookup tables, shuffling and playing
the requested rounds. The benchmark also measures process startup and
printing the results. Returns round to the nearest hundredth with ties to
even. TypeScript's `formatReturnHalfEven` corrects exact halfway cases
where `toFixed(2)` would round away from zero.

Final balances and elapsed time go to stdout. Above 1,000 rounds, stderr
shows `Progress: N%` every `floor(rounds / 100)` rounds. Each update starts
with a tab and ends with a carriage return. As on `main`, the last update
can be below 100% when the interval doesn't divide the round count.

## Keeping the ports in sync

Each port has four source files. The names follow the language's conventions.

| File | Responsibility |
| --- | --- |
| `main` (`Program` in C#) | Parse arguments, time the run and report results. |
| `strategies` | Define the hard, soft and pair strategy charts. |
| `tables` | Evaluate hands and build the opening, draw and payout tables. |
| `engine` | Shuffle the shoe, play hands, settle bets and report progress. |

C and C++ compile a single translation unit. Their engines and tables live
in `engine.h` and `tables.h`. In C#, `Engine.cs` and `Tables.cs` share a
partial class so the tables stay private to the engine.

Each seat owns one score. A split starts with two hands. A re-split
increases the total up to four, and only a completed hand advances the
finished count. The seat keeps the first score and adds the remaining
`(seat, score)` pairs to `extras`. Split aces get one card each. A 21
after a split pays even money. The dealer stands on soft 17 and skips
drawing when every hand is a natural, a bust or a doubled bust. Those three
have the lowest scores, so one comparison checks the rule.

Each strategy is selected by the dealer's upcard. Two spare slots hold the
other rules. `DEALER` draws to 17. `STAND_ALL` applies when the dealer has a
natural: every seat keeps its opening total, so a natural counts as 21 and
pushes while everything else loses.

The opening and draw tables use 16 entries per row. Each step stores the
next state and the Hi-Lo change to add to the shoe's running count.

| State | Meaning |
| --- | --- |
| Below `SCORE_COUNT` | A finished hand. Bust, natural and doubled bust have special scores. Other doubled hands add `DOUBLED_OFFSET` to the total. |
| `SPLIT` | Play the pair as separate hands, subject to the split limit. |
| From `HIT_BASE` to just below `DOUBLE_DOWN_BASE` | Draw and decide again. |
| `DOUBLE_DOWN_BASE` and above | Double the bet, draw once and stop. |

Drawing states add the hand total to the corresponding base. A soft hand
adds another `TOTAL_COUNT` so the next draw can adjust the ace if needed.

The shuffle uses [splitmix32](https://github.com/bryc/code/blob/master/jshash/PRNGs.md)
and scales each 32-bit number down with a multiply and shift.
The original simulators dealt from the end of the shoe. These ports read
forward, so they mirror the swap indices. Python shuffles in the original
order and reverses the shoe once before dealing.

CPython's integer arithmetic is slow at this size, so it packs a whole shoe of
random numbers into one large integer and computes them together. PyPy
compiles the plain loop and is much slower with large integers, so it uses
the loop. Both produce the same numbers.

These implementation differences had a measurable benefit on an M4 Max.
Recheck them when changing the shared algorithm or the toolchains.

| Port | Difference |
| --- | --- |
| C, C++, Rust, Swift | Compute the swap targets for 52 cards, then swap them. The compiler turns the first loop into vector instructions. The other ports use one loop. |
| Swift, C# | Store each game's cards and hands inline. |
| Rust, Swift, C# | List games by number. The other ports list references to them. |
| C# | Turn off profile-guided optimization, which slows this code down. |
| TypeScript | Pack the state and signed count change into one 16-bit entry. Count unfinished hands with `Number(condition)`, because a conditional expression compiles to a branch. Create the game lists again for each batch of shoes, because Node can be slower at storing references in a long-lived array. |
| Python | Play one game at a time, because interpreter overhead outweighs wrong guesses. Reverse the shuffled shoe once. Run the draw loops inline. |

## Benchmark and verify

`./bench.sh` builds and times all eight ports, including the additional
runtime and ahead-of-time variants. It targets the macOS arm64 toolchain and
writes local `results.md` and `results.json` files. Individual build commands
are in each language's README.

After building, run the following from the repository root.

```sh
python3 verify.py                    # All 12 benchmark entries
python3 verify.py --long             # Also compare one million seeded rounds
python3 verify.py C Rust Node Python # Only the named entries
```

The checks compare each player's earnings and return, the casino balance and
the requested round count with results captured from the original C simulator
at `7a59c32`. Cases include the four-hand split limit, a shoe change,
halfway rounding and exact stderr output on both sides of the progress
threshold.
