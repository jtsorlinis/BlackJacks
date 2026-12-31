#!/bin/bash

ROUNDS='1000000'

echo "Building AsmBlackJack"
cd AsmBlackJack
xmake -y
cd ..

echo "Building CBlackJack"
cd CBlackJack
xmake -y
cd ..

echo "Building CPPBlackJack"
cd CPPBlackJack
xmake -y
cd ..

echo "Building CSharpBlackJack"
cd CSharpBlackJack
dotnet build -c release
dotnet publish
cd ..

echo "Building GoBlackJack"
cd GoBlackJack
GOEXPERIMENT=simd go build
cd ..

echo "Building RustBlackJack"
cd RustBlackJack
cargo build --release
cd ..

echo "Building SwiftBlackJack"
cd SwiftBlackJack
xmake -y
cd ..

echo "Building TSBlackJack (Bun AOT)"
cd TSBlackJack
bun compile main.ts --outfile TSBlackJack
cd ..

# Node strips TypeScript types on every launch unless its compile cache is on;
# the warmup runs fill the cache so Node isn't timed stripping types
export NODE_COMPILE_CACHE="$(mktemp -d)"

hyperfine --warmup 1 --min-runs 3 -L num_rounds $ROUNDS --export-json results.json \
-n Assembly "AsmBlackJack/build/bin/AsmBlackJack {num_rounds}" \
-n C "CBlackJack/build/bin/CBlackJack {num_rounds}" \
-n C++ "CPPBlackJack/build/bin/CPPBlackJack {num_rounds}" \
-n Rust "RustBlackJack/target/release/rust_black_jack {num_rounds}" \
-n Swift "SwiftBlackJack/build/bin/SwiftBlackJack {num_rounds}" \
-n C# "dotnet CSharpBlackJack/bin/Release/net11.0/CSharpBlackJack.dll {num_rounds}" \
-n "C# (AOT)" "CSharpBlackJack/bin/Release/net11.0/osx-arm64/native/CSharpBlackJack {num_rounds}" \
-n Go "GoBlackJack/GoBlackJack {num_rounds}" \
-n Node "node TSBlackJack/. {num_rounds}" \
-n Bun "bun TSBlackJack/main.ts {num_rounds}" \
-n "Bun (AOT)" "TSBlackJack/TSBlackJack {num_rounds}" \
-n Python "python3 PyBlackJack/main.py {num_rounds}" \
|| exit 1

# hyperfine 2.0 dropped --sort, so build the results table from the JSON export, fastest first
jq -r '.results | sort_by(.summary.time_wall_clock.mean)[]
  | [.name, (.summary.time_wall_clock | .mean, .stddev), .summary.memory_peak_resident.mean]
  | @tsv' results.json |
awk -F'\t' '
BEGIN {
  printf "| %-10s | %17s | %8s | %12s |\n", "Language", "Wall time [ms]", "Relative", "Memory [MiB]"
  print "|:-----------|------------------:|---------:|-------------:|"
}
NR == 1 { best = $2 }
{ printf "| %-10s | %8.1f ± %6.1f | %7.2fx | %12.1f |\n", $1, $2 * 1000, $3 * 1000, $2 / best, $4 / 1048576 }
' > results.md

echo
cat results.md
exit 0