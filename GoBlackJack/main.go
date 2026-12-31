//go:build goexperiment.simd

package main

import (
	"os"
	"strconv"
	"time"
)

func usage() {
	os.Stderr.WriteString("Usage: GoBlackJack [rounds [seed]]\n")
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
	out := make([]byte, 0, 512)
	for i, amount := range balances {
		casino -= amount
		out = strconv.AppendInt(append(out, "Player "...), int64(i+1), 10)
		out = strconv.AppendInt(append(out, " earnings: "...), amount, 10)
		out = strconv.AppendFloat(append(out, "\t\tReturn: "...), float64(amount)/(float64(rounds)*bet)*100, 'f', 2, 64)
		out = append(out, "%\n"...)
	}
	out = strconv.AppendInt(append(out, "Casino earnings: "...), casino, 10)
	out = strconv.AppendInt(append(out, "\nPlayed "...), int64(rounds), 10)
	out = strconv.AppendFloat(append(out, " rounds in "...), elapsed.Seconds(), 'f', 3, 64)
	os.Stdout.Write(append(out, " seconds\n"...))
}
