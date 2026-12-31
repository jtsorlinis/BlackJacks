"""Check simulator arguments, results and progress across the ports."""

import argparse
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parent
COMMANDS = {
    "Asm": ["AsmBlackJack/build/bin/AsmBlackJack"],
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
}

# Recorded at 7a59c32 by assigning state before the initial CardPile__shuffle.
# Seed 223375 deals five consecutive eights to seat one, reaching the four-hand limit.
# Seed 42 crosses its first shuffle boundary between rounds 22 and 23.
# Seed 2 leaves every return in the 400-round case halfway between two hundredths.
CASES = [
    (1, 0, [0, -10, -10, 10, -10]),
    (1, 223375, [-40, -10, -10, -10, -10]),
    (22, 42, [-70, 15, 35, 80, 15]),
    (23, 42, [-80, 5, 25, 70, 5]),
    (400, 2, [145, -455, 195, -415, 25]),
    (1000, 42, [670, 295, -595, 190, 240]),
    (1001, 42, [680, 285, -585, 180, 230]),
    (10007, 2**32 - 1, [-515, 2340, 3060, 2530, -1050]),
]
LONG_CASE = (1000000, 12345, [26200, 16685, 17465, 2320, 4605])


def progress(rounds):
    if rounds <= 1000:
        return b""
    step = rounds // 100
    return "".join(
        f"\tProgress: {played * 100 // rounds}%\r"
        for played in range(step, rounds + 1, step)
    ).encode()


def check_output(command, rounds, expected):
    result = subprocess.run(command, cwd=ROOT, capture_output=True, check=True)
    if result.stderr != progress(rounds):
        raise SystemExit(f"{command} produced unexpected progress: {result.stderr!r}")
    lines = result.stdout.decode().splitlines()
    balances = [
        f"Player {seat} earnings: {amount}\t\tReturn: {amount / (rounds * 10) * 100:.2f}%"
        for seat, amount in enumerate(expected, 1)
    ]
    balances.append(f"Casino earnings: {-sum(expected)}")
    if lines[:-1] != balances or not re.fullmatch(
        rf"Played {rounds} rounds in [0-9]+\.[0-9]{{3}} seconds", lines[-1]
    ):
        raise SystemExit(f"{command} produced {lines!r}, expected {balances!r} and elapsed time")


def check(name, rounds, seed, expected):
    command = [*COMMANDS[name], str(rounds), str(seed)]
    check_output(command, rounds, expected)


def check_invalid_arguments(name):
    for args in [("+1",), ("-1",), ("1", "+1"), ("1", "-0"), ("1", "-1"), ("1", str(2**32))]:
        command = [*COMMANDS[name], *args]
        result = subprocess.run(command, cwd=ROOT, capture_output=True)
        if result.returncode == 0 or result.stdout or not result.stderr.startswith(b"Usage:"):
            raise SystemExit(f"Expected {command} to be rejected with a usage message")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--long", action="store_true", help="also check one million rounds")
    parser.add_argument("ports", nargs="*", help=", ".join(COMMANDS))
    args = parser.parse_args()
    for name in args.ports or COMMANDS:
        if name not in COMMANDS:
            parser.error(f"Unknown port {name}")
        check_invalid_arguments(name)
        for case in CASES:
            check(name, *case)
        if args.long:
            check(name, *LONG_CASE)
        print(f"{name} passed", flush=True)


if __name__ == "__main__":
    main()
