#include <charconv>
#include <chrono>
#include <cstdlib>
#include <iomanip>
#include <iostream>
#include <mimalloc-new-delete.h>
#include <string_view>

#include "engine.h"

[[noreturn]] static void usage() {
  std::cerr << "Usage: CPPBlackJack [rounds [seed]]\n";
  std::exit(EXIT_FAILURE);
}

template <typename T>
static T parse(std::string_view text) {
  T n;
  auto end = text.data() + text.size();
  auto [ptr, ec] = std::from_chars(text.data(), end, n);
  if (ec != std::errc{} || ptr != end) usage();
  return n;
}

int main(int argc, char** argv) {
  using namespace std::chrono;
  int rounds = argc > 1 ? parse<int>(argv[1]) : 1000000;
  if (argc > 3 || rounds <= 0) usage();
  auto seed = argc > 2 ? parse<uint64_t>(argv[2])
                       : uint64_t(system_clock::now().time_since_epoch().count());
  auto start = steady_clock::now();
  auto earnings = simulate(rounds, seed);
  duration<double> elapsed = steady_clock::now() - start;
  int64_t casino = 0;
  std::cout << std::fixed << std::setprecision(2);
  for (int i = 0; i < PLAYERS; ++i) {
    casino -= earnings[i];
    std::cout << "Player " << i + 1 << " earnings: " << earnings[i]
              << "\t\tReturn: " << earnings[i] / (double(rounds) * BET) * 100 << "%\n";
  }
  std::cout << "Casino earnings: " << casino << "\nPlayed " << rounds
            << " rounds in " << std::setprecision(3) << elapsed.count() << " seconds\n";
}
