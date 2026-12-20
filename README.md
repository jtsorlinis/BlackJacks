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

## Run

Each executable accepts `[rounds [seed]]`. The default is 1,000,000 rounds.
Supply a positive round count up to 2,147,483,647 and an optional unsigned
64-bit decimal seed. Use digits only for both arguments.
For example, these runs play identical deals.

```sh
(cd CBlackJack && xmake r CBlackJack 1000000 42)
(cd RustBlackJack && cargo run --release -- 1000000 42)
node TSBlackJack/. 1000000 42
python3 PyBlackJack/main.py 1000000 42
```

With a seed, all languages use the same Wyrand stream and Fisher–Yates
shuffle. Without a seed, Python and TypeScript use their runtime random
generators and the other ports use time-seeded Wyrand. The seeded paths in
Python and TypeScript use large integers and cost more than their defaults.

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
drawing when every hand is a natural, a bust or a doubled bust. The
`needsDealer` helper checks that rule for both primary and extra hands.

The opening and draw tables use 16 entries per row. Each step stores the
next state and the Hi-Lo change to add to the shoe's running count. The
first draw lookup peeks at the next card. Only hits and doubles consume
it. The extra slot at the end of the shoe makes a final peek safe.

| State | Meaning |
| --- | --- |
| Below `SCORE_COUNT` | A finished hand. Bust and natural have special scores. Doubled hands add `DOUBLED_OFFSET` to the score. |
| `SPLIT` | Play the pair as separate hands, subject to the split limit. |
| From `HIT_BASE` to just below `DOUBLE_DOWN_BASE` | Draw and decide again. |
| `DOUBLE_DOWN_BASE` and above | Double the bet, draw once and stop. |

Drawing states add the hand total to the corresponding base. A soft hand
adds another `TOTAL_COUNT` so the next draw can adjust the ace if needed.

The seeded shuffle uses [Wyrand](https://github.com/lemire/testingRNG)
and [multiply-high range reduction](https://github.com/lemire/FastShuffleExperiments).
The original simulators dealt from the end of the shoe. These ports read
forward, so they mirror the swap indices. Python shuffles in the original
order and reverses the shoe once before dealing.

These implementation differences had a measurable benefit on an M4 Max.
Recheck them when changing the shared algorithm or the toolchains.

| Port | Difference |
| --- | --- |
| C, C++, Swift | Generate five shuffle indices at a time and apply the swaps in order. |
| Swift | Call the five seats explicitly in deal order. |
| Rust | Use a `Rank` enum and allocate one draw row per possible byte value. |
| Go | Look up the number of cards consumed on the first draw in `firstDraw`. |
| TypeScript | Pack the state and signed count change into one 16-bit entry. |
| Python | Reverse the shuffled shoe once. Cache the first draw row and card consumption in each opening entry. Run the draw loops inline. |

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
at `db22547`. Cases include the four-hand split limit, a shoe change, a
shuffle retry, halfway rounding and exact stderr output on both sides of
the progress threshold.
Python, PyPy, Node and Bun also replay fixed runtime random streams against
their original default deals without passing a simulator seed.
