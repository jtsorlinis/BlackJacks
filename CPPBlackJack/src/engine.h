#pragma once

#include <array>
#include <cstdint>

inline constexpr int PLAYERS = 5;
inline constexpr int BET = 10;
using Earnings = std::array<int64_t, PLAYERS>;

Earnings simulate(int rounds, uint64_t seed);
