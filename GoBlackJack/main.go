package main

import (
	"fmt"
	"os"
	"strconv"
	"time"
)

func usage() {
	fmt.Fprintln(os.Stderr, "Usage: GoBlackJack [rounds [seed]]")
	os.Exit(1)
}

func main() {
	rounds, seed := 1000000, uint32(time.Now().Unix())
	if len(os.Args) > 3 {
		usage()
	}
	if len(os.Args) >= 2 {
		n, err := strconv.ParseUint(os.Args[1], 10, 31)
		if err != nil || n == 0 {
			usage()
		}
		rounds = int(n)
	}
	if len(os.Args) == 3 {
		n, err := strconv.ParseUint(os.Args[2], 10, 32)
		if err != nil {
			usage()
		}
		seed = uint32(n)
	}
	start := time.Now()
	balances := simulate(rounds, seed)
	elapsed := time.Since(start)
	var casino int64
	for i, amount := range balances {
		casino -= amount
		fmt.Printf("Player %d earnings: %d\t\tReturn: %.2f%%\n", i+1, amount, float64(amount)/(float64(rounds)*bet)*100)
	}
	fmt.Printf("Casino earnings: %d\nPlayed %d rounds in %.3f seconds\n", casino, rounds, elapsed.Seconds())
}
