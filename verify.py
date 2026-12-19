"""Compare the built simulators to fixed deals from the original C engine."""

import argparse
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent
COMMANDS = {
    "C": ["CBlackJack/build/bin/CBlackJack"],
    "C++": ["CPPBlackJack/build/bin/CPPBlackJack"],
    "Rust": ["RustBlackJack/target/release/rust_black_jack"],
    "Swift": ["SwiftBlackJack/build/bin/SwiftBlackJack"],
    "Go": ["GoBlackJack/GoBlackJack"],
    "C#": ["dotnet", "CSharpBlackJack/bin/Release/net11.0/CSharpBlackJack.dll"],
    "C#-AOT": ["CSharpBlackJack/bin/Release/net11.0/osx-arm64/native/CSharpBlackJack"],
    "Node": ["node", "TSBlackJack/."],
    "Bun": ["bun", "TSBlackJack/main.ts"],
    "Bun-AOT": ["TSBlackJack/TSBlackJack"],
    "Python": ["python3", "PyBlackJack/main.py"],
    "PyPy": ["pypy3", "PyBlackJack/main.py"],
}

# Recorded at db22547 by assigning state before the initial CardPile__shuffle.
# Seed 42 crosses its first shuffle boundary between rounds 22 and 23.
# The last short case forces a rejected first draw by making the RNG input zero.
CASES = [
    (1, 0, [-10, -10, -10, -10, -10]),
    (22, 42, [-95, -40, -95, 0, 15]),
    (23, 42, [-95, -40, -105, 0, -5]),
    (10007, 2**64 - 1, [3865, 1360, 2500, 1770, 265]),
    (20001, 6884282663029611473, [1860, 1555, 65, -1530, -1830]),
]
LONG_CASE = (1000000, 42, [12525, 15035, 31495, 48550, 39855])


def check(name, rounds, seed, expected):
    command = [*COMMANDS[name], str(rounds), str(seed)]
    lines = subprocess.check_output(command, cwd=ROOT, text=True).splitlines()
    balances = [
        f"Player {seat} earnings: {amount}\t\tReturn: {amount / (rounds * 10) * 100:.2f}%"
        for seat, amount in enumerate(expected, 1)
    ]
    balances.append(f"Casino earnings: {-sum(expected)}")
    if lines[:-1] != balances or not re.fullmatch(
        rf"Played {rounds} rounds in [0-9]+\.[0-9]{{3}} seconds", lines[-1]
    ):
        raise SystemExit(f"{command} produced {lines!r}, expected {balances!r} and elapsed time")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--long", action="store_true", help="also check one million rounds")
    parser.add_argument("ports", nargs="*", help=", ".join(COMMANDS))
    args = parser.parse_args()
    for name in args.ports or COMMANDS:
        if name not in COMMANDS:
            parser.error(f"Unknown port {name}")
        for case in CASES:
            check(name, *case)
        if args.long:
            check(name, *LONG_CASE)
        print(f"{name} passed", flush=True)


if __name__ == "__main__":
    main()
