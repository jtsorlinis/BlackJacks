import sys
import time

from engine import BET, simulate


def main():
    args = sys.argv[1:]
    if len(args) > 2 or any(not (s.isascii() and s.isdecimal()) for s in args):
        sys.exit("Usage: main.py [rounds [seed]]")
    rounds = int(args[0]) if args else 1_000_000
    seed = int(args[1]) if len(args) == 2 else None
    if not 1 <= rounds <= 0x7fffffff or (seed is not None and seed >= 1 << 64):
        sys.exit("Usage: main.py [rounds [seed]]")

    start = time.perf_counter()
    earnings = simulate(rounds, seed)
    seconds = time.perf_counter() - start
    for seat, amount in enumerate(earnings, 1):
        percent = amount / (rounds * BET) * 100
        print(f"Player {seat} earnings: {amount}\t\tReturn: {percent:.2f}%")
    print(f"Casino earnings: {-sum(earnings)}")
    print(f"Played {rounds} rounds in {seconds:.3f} seconds")


if __name__ == "__main__":
    main()
