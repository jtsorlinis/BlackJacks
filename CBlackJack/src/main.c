#include "engine.h"

#include "strategies.h"

#include <errno.h>
#include <inttypes.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

static void usage(void) {
  fprintf(stderr, "Usage: CBlackJack [rounds [seed]]\n");
  exit(EXIT_FAILURE);
}

static uint64_t number(const char *arg, uint64_t max) {
  char *end;
  errno = 0;
  uint64_t n = strtoull(arg, &end, 10);
  if (errno || *arg < '0' || *arg > '9' || *end || n > max) usage();
  return n;
}

int main(int argc, char **argv) {
  if (argc > 3) usage();
  int rounds = argc > 1 ? number(argv[1], INT_MAX) : 1000000;
  uint64_t seed = argc > 2 ? number(argv[2], UINT64_MAX) : (uint64_t)time(NULL);
  if (!rounds) usage();
  struct timespec start, end;
  clock_gettime(CLOCK_MONOTONIC, &start);
  char *hard = array_to_map(strat_hard, 21);
  char *soft = array_to_map(strat_soft, 10);
  char *pairs = array_to_map(strat_split, 9);
  init_tables((Charts){hard, soft, pairs});
  free(hard);
  free(soft);
  free(pairs);

  Results results = {0};
  while (results.rounds < rounds) play_shoe(&seed, &results, rounds);
  clock_gettime(CLOCK_MONOTONIC, &end);

  int64_t casino = 0;
  for (int i = 0; i < PLAYERS; i++) {
    int64_t earnings = results.earnings[i];
    casino -= earnings;
    printf("Player %d earnings: %" PRId64 "\t\tReturn: %.2f%%\n",
           i + 1, earnings, earnings / ((double)rounds * BET) * 100);
  }
  printf("Casino earnings: %" PRId64 "\n", casino);
  printf("Played %d rounds in %.3f seconds\n", rounds,
         (end.tv_sec - start.tv_sec) + (end.tv_nsec - start.tv_nsec) / 1e9);
  return 0;
}
