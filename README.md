# BlackJack Benchmarks/Simulators

Eight single-threaded simulators play five seats against the dealer with an
eight-deck shoe, a 52-card cut, basic strategy and Hi-Lo betting. A round
includes all five seats and any splits. The base bet is 10. Each return is
net earnings divided by the number of rounds times the base bet.

Each port builds lookup tables from its strategy charts. An opening pair of
cards and the dealer's upcard select the first action. A draw updates the hand
state and running count together. Finished hands use a payout table in units
of half a bet, including the 3-to-2 natural payout. The casino balance is the
negative sum of the five player balances. Only final results are printed.

## Run

Each executable accepts `[rounds [seed]]`. The default is 1,000,000 rounds.
Supply a positive round count up to 2,147,483,647 and an optional unsigned
64-bit decimal seed. For example, these runs play identical deals.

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
at `db22547`. Cases include a shoe change and a shuffle retry.
