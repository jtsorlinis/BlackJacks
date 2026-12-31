#include <charconv>
#include <chrono>
#include <cstdlib>
#include <cstdio>
#include <string_view>

#include "engine.h"

[[noreturn]] static void usage() {
  std::fputs("Usage: CPPBlackJack [rounds [seed]]\n", stderr);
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
  auto seed = argc > 2 ? parse<uint32_t>(argv[2])
                       : uint32_t(system_clock::now().time_since_epoch().count());
  auto start = steady_clock::now();
  int64_t earnings[SEATS];
  simulate(rounds, seed, earnings);
  duration<double> elapsed = steady_clock::now() - start;
  long long casino = 0;
  for (int i = 0; i < SEATS; ++i) {
    casino -= earnings[i];
    std::printf("Player %d earnings: %lld\t\tReturn: %.2f%%\n", i + 1, (long long)earnings[i],
                earnings[i] / (double(rounds) * int(BET)) * 100);
  }
  std::printf("Casino earnings: %lld\nPlayed %d rounds in %.3f seconds\n", casino, rounds, elapsed.count());
}
