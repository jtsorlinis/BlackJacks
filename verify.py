"""Check simulator arguments, results and progress across the ports."""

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
# Seed 3477 deals five consecutive eights to seat one, reaching the four-hand limit.
# Seed 42 crosses its first shuffle boundary between rounds 22 and 23.
# The last short case forces a rejected first draw by making the RNG input zero.
CASES = [
    (1, 0, [-10, -10, -10, -10, -10]),
    (1, 3477, [40, 10, 20, 10, 20]),
    (22, 42, [-95, -40, -95, 0, 15]),
    (23, 42, [-95, -40, -105, 0, -5]),
    (400, 42, [-510, -25, -220, -205, -430]),
    (1000, 42, [-375, -35, -320, -745, -950]),
    (1001, 42, [-385, -25, -310, -725, -970]),
    (10007, 2**64 - 1, [3865, 1360, 2500, 1770, 265]),
    (20001, 6884282663029611473, [1860, 1555, 65, -1530, -1830]),
]
LONG_CASE = (1000000, 42, [12525, 15035, 31495, 48550, 39855])


def progress(rounds):
    if rounds <= 1000:
        return b""
    step = rounds // 100
    return "".join(
        f"\tProgress: {played * 100 // rounds}%\r"
        for played in range(step, rounds + 1, step)
    ).encode()


def check_output(command, rounds, expected, cwd=ROOT):
    result = subprocess.run(command, cwd=cwd, capture_output=True, check=True)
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


def check_signed_arguments(name):
    for args in [("+1",), ("-1",), ("1", "+1"), ("1", "-0"), ("1", "-1")]:
        command = [*COMMANDS[name], *args]
        result = subprocess.run(command, cwd=ROOT, capture_output=True)
        if result.returncode == 0 or result.stdout or not result.stderr.startswith(b"Usage:"):
            raise SystemExit(f"Expected {command} to reject signed arguments with a usage message")


def check_default_shuffle(name):
    # Replay runtime randomness from db22547 without passing a simulator seed.
    rounds = 10007
    runtime = COMMANDS[name][0]
    if name in ("Python", "PyPy"):
        script = """
import random, runpy
random.seed(42)
runpy.run_path("main.py", run_name="__main__")
"""
        command = [runtime, "-c", script, str(rounds)]
        expected = [595, 2360, 1360, -455, 125]
        check_output(command, rounds, expected, ROOT / "PyBlackJack")
    elif name in ("Node", "Bun"):
        script = """
let state = 42;
Math.random = () => {
  state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
  return state / 4294967296;
};
process.argv = ["node", "main.ts", process.argv.at(-1)];
await import("./main.ts");
"""
        flags = ["--input-type=module"] if name == "Node" else []
        command = [runtime, *flags, "-e", script, str(rounds)]
        expected = [-1185, 1910, -920, 875, 1170]
        check_output(command, rounds, expected, ROOT / "TSBlackJack")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--long", action="store_true", help="also check one million rounds")
    parser.add_argument("ports", nargs="*", help=", ".join(COMMANDS))
    args = parser.parse_args()
    for name in args.ports or COMMANDS:
        if name not in COMMANDS:
            parser.error(f"Unknown port {name}")
        check_signed_arguments(name)
        for case in CASES:
            check(name, *case)
        check_default_shuffle(name)
        if args.long:
            check(name, *LONG_CASE)
        print(f"{name} passed", flush=True)


if __name__ == "__main__":
    main()
