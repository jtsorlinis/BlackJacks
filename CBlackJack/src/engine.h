#pragma once

#include <arm_neon.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#define INLINE static inline __attribute__((always_inline))
#define UNLIKELY(x) __builtin_expect(!!(x), 0)
#define STEP 0x9e3779b9u
#define N(x) vdupq_n_u8(x)

enum {
  CARDS = 416, CUT = 52, SEATS = 5, DEALER = 5, LANES = 128, GROUPS = LANES / 16,
  HALF = 4, BLOCKS = GROUPS / HALF, GROUP_SHOES = 16 * 448, SHOE = 448, READY = 384, REST = READY + 16, SEED = 432, UNFINISHED = 436, BATCHES = READY / 8, AHEAD = 3,
  SHOE_ROUNDS = 31, BET = 10, BET_UNIT = 5, SOFT = 20, DOUBLED = 40, SPLIT = 80,
  STATES = 96, FINISHED = 0x80, FINISHED_DOUBLED = 0xa0
};

typedef uint8x16_t V;
typedef union { V v; uint8_t b[16]; } B;
typedef union { uint16x8_t v[2]; uint16_t h[16]; } H;
typedef struct {
  B cards[15], hard, soft, splits, doubles, count, needed, bet, live, rounds;
  H pos, last;
  struct { B score, stake; } result[SEATS + 1];
  B todo, total, is_hard, split, extra_needed, extra_count, pad[18];
} Group;
_Static_assert(sizeof(Group) == 1024, "group size");

typedef struct { uint32_t lane, hand; int64_t sum; } Extra;
typedef struct { uint64_t half[BLOCKS]; uint32_t played; } Round;

static _Alignas(128) Group groups[GROUPS];
static _Alignas(128) uint8_t shoes[LANES * SHOE + 64];
static _Alignas(128) uint8_t next_states[11 * STATES * 16 + 4096];
static _Alignas(64) uint8_t decks[4 * SHOE];
static _Alignas(64) Extra extra_hands[LANES * 21 + 2];
static int64_t totals[SEATS];
#define D13 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10
#define D104 D13, D13, D13, D13, D13, D13, D13, D13
static const _Alignas(64) uint8_t fresh[CARDS] = {D104, D104, D104, D104};

enum { P2 = 1, P3 = 2, P4 = 4, P6 = 8, P7 = 16, P8 = 32, P9 = 64, PA = 128 };
enum { H9 = 1, H10 = 2, H11 = 4, S13 = 8, S15 = 16, S17 = 32, S18 = 64 };

static const B HARD_LIMITS = {.b = {17, 17, 13, 13, 12, 12, 12, 17, 17, 17, 17}};
static const B SOFT_LIMITS = {.b = {7, 9, 8, 8, 8, 8, 8, 8, 8, 9, 9}};
static const B SPLIT_RANKS = {.b = {
  0, PA | P8, PA | P9 | P8 | P7 | P6 | P3 | P2, PA | P9 | P8 | P7 | P6 | P3 | P2,
  PA | P9 | P8 | P7 | P6 | P3 | P2, PA | P9 | P8 | P7 | P6 | P4 | P3 | P2,
  PA | P9 | P8 | P7 | P6 | P4 | P3 | P2, PA | P8 | P7 | P3 | P2, PA | P9 | P8,
  PA | P9 | P8, PA | P8}};
static const B DOUBLE_HANDS = {.b = {
  0, 0, H11 | H10, H11 | H10 | H9 | S18 | S17, H11 | H10 | H9 | S18 | S17 | S15,
  H11 | H10 | H9 | S18 | S17 | S15 | S13, H11 | H10 | H9 | S18 | S17 | S15 | S13,
  H11 | H10, H11 | H10, H11 | H10, H11}};
static const B RANK_BITS = {.b = {0, PA, P2, P3, P4, 0, P6, P7, P8, P9}};
static const B HILO = {.b = {0, 255, 1, 1, 1, 1, 1, 0, 0, 0, 255}};
static const B ACE11 = {.b = {0, 11}};
static const B LANE = {.b = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15}};
static const B BITS = {.b = {1, 2, 4, 8, 16, 32, 64, 128, 1, 2, 4, 8, 16, 32, 64, 128}};
static const B HAND_BITS[2] = {{.b = {0, 0, 0, 0, 0, 0, 0, 0, 0, H9, H10, H11}},
                               {.b = {0, 0, 0, 0, 0, 0, 0, 0, 0, S13, S13, S15, S15, S17, S18}}};

static void build_next_states(void) {
  uint8_t *out = next_states;
  for (int up = 0; up < 11; up++) {
    int hard = HARD_LIMITS.b[up], soft = SOFT_LIMITS.b[up], doubles = DOUBLE_HANDS.b[up];
    for (int state = 0; state < STATES; state++) {
      int split = state >= SPLIT, doubled = !split && state >= DOUBLED;
      int start = split ? state - SPLIT : doubled ? state - DOUBLED : state;
      int has_ace = split ? start == 1 : start > SOFT;
      if (!split && has_ace) start -= SOFT;
      for (int card = 0; card < 16; card++) {
        int total = start + card, ace = (has_ace || card == 1) && total <= 11;
        int index = ace ? total + SOFT : total, value = total > 21 ? 0 : ace ? total + 10 : total;
        int next = value | FINISHED, limit = ace ? soft : hard;
        if (split && start < 2) next = start ? next : FINISHED;
        else if (split && (HAND_BITS[(index + 2 * ace) >> 4 & 1].b[(index + 2 * ace) & 15] & doubles) && index < 30) next = index + DOUBLED;
        else if (doubled) next = value + FINISHED_DOUBLED;
        else if (total < limit) next = index;
        *out++ = next;
      }
    }
  }
}

#define VEOR3(a, b, c) vreinterpretq_s32_u8(veor3q_u8(vreinterpretq_u8_u32(a), vreinterpretq_u8_u32(b), vreinterpretq_u8_u32(c)))
static _Alignas(64) uint8_t targets[(BATCHES + AHEAD) * 64];
static const uint32_t FIRST[4] = {STEP, 2 * STEP, 3 * STEP, 4 * STEP};
static const int32_t RANGE_LOW[4] = {416 << 15, 415 << 15, 414 << 15, 413 << 15};
static const int32_t RANGE_HIGH[4] = {412 << 15, 411 << 15, 410 << 15, 409 << 15};

static void prepare_shuffle(uint32_t seed) {
  for (int d = 0; d < 4; d++, seed += (415 - 8 * AHEAD) * STEP)
    for (int i = 0; i < 8 * AHEAD; i++) {
      uint32_t r = seed += STEP;
      r = (r ^ r >> 16) * 0x21f0aaad;
      r = (r ^ r >> 15) * 0x735a2d97;
      r ^= r >> 15;
      uint16_t target = (uint64_t)r * (CARDS - i) >> 32;
      memcpy(targets + (BATCHES + (i >> 3)) * 64 + 16 * d + 2 * (i & 7), &target, 2);
    }
}

static __attribute__((noinline)) void shuffle_four(uint8_t *restrict s0, uint8_t *restrict s1, uint8_t *restrict s2,
                                                    uint8_t *restrict s3, uint32_t seed) {
  static uint32_t K[5] = {4 * STEP, 8 << 15, 0x21f0aaad, 0x735a2d97, 0x80000000};
  uint32x4_t step4 = vld1q_dup_u32(K), m1 = vld1q_dup_u32(K + 2), m2 = vld1q_dup_u32(K + 3), top_bit = vld1q_dup_u32(K + 4), t0, t1, t2, t3;
  int32x4_t eight = vreinterpretq_s32_u32(vld1q_dup_u32(K + 1)), ahead = vdupq_n_s32(8 * AHEAD << 15);
#define START(s, t)                                                               \
  t = vaddq_u32(vld1q_u32(FIRST), vdupq_n_u32(seed + 8 * AHEAD * STEP));          \
  memcpy(s + SEED, &seed, 4);                                                     \
  s[UNFINISHED] = 1;                                                              \
  seed += 415 * STEP
  START(s0, t0); START(s1, t1); START(s2, t2); START(s3, t3);
  for (int i = 0; i < CARDS; i += 32) {
    V one = vld1q_u8(fresh + i), two = vld1q_u8(fresh + i + 16);
    for (int d = 0; d < 4; d++) vst1q_u8(decks + d * SHOE + i, one), vst1q_u8(decks + d * SHOE + i + 16, two);
  }
  memcpy(targets, targets + BATCHES * 64, AHEAD * 64);
  int32x4_t low = vsubq_s32(vld1q_s32(RANGE_LOW), ahead), high = vsubq_s32(vld1q_s32(RANGE_HIGH), ahead);
  uint8_t *top = decks + CARDS - 1, *at = targets;
#define SWAP(d, r, x, p, l)                                                       \
  do {                                                                            \
    uint64_t target = (l) == 3 ? r >> 48 : r >> (16 * (l)) & 0xffff;              \
    uint8_t mine = top[(d) * SHOE - (p)], *slot = decks + (d) * SHOE + target;    \
    uint64_t theirs = *slot;                                                      \
    *slot = mine;                                                                 \
    x = (p) ? (x & ~(255ull << (8 * (p)))) | theirs << (8 * (p)) : theirs;        \
  } while (0)
#define BATCH()                                                                   \
  do {                                                                            \
    uint64_t x0 = 0, x1 = 0, x2 = 0, x3 = 0, r0, r1, r2, r3, h0, h1, h2, h3;      \
    memcpy(&r0, at, 8); memcpy(&h0, at + 8, 8); memcpy(&r1, at + 16, 8); memcpy(&h1, at + 24, 8); \
    memcpy(&r2, at + 32, 8); memcpy(&h2, at + 40, 8); memcpy(&r3, at + 48, 8); memcpy(&h3, at + 56, 8); \
    uint32x4_t c_1 = vaddq_u32(t0, step4); uint32x4_t p_2 = vshrq_n_u32(t0, 16); \
    uint32x4_t q_3 = vshrq_n_u32(c_1, 16); uint32x4_t p_4 = veorq_u32(t0, p_2); \
    uint32x4_t q_5 = veorq_u32(c_1, q_3); uint32x4_t p_6 = vmulq_u32(p_4, m1); \
    uint32x4_t q_7 = vmulq_u32(q_5, m1); uint32x4_t ph_8 = vshrq_n_u32(p_6, 15); \
    uint32x4_t qh_9 = vshrq_n_u32(q_7, 15); uint32x4_t p_10 = veorq_u32(p_6, ph_8); SWAP(0, r0, x0, 0, 0); \
    uint32x4_t q_11 = veorq_u32(q_7, qh_9); uint32x4_t p_12 = vmulq_u32(p_10, m2); \
    uint32x4_t q_13 = vmulq_u32(q_11, m2); uint32x4_t ph_14 = vshrq_n_u32(p_12, 15); SWAP(1, r1, x1, 0, 0); \
    uint32x4_t qh_15 = vshrq_n_u32(q_13, 15); int32x4_t p_16 = VEOR3(p_12, ph_14, top_bit); \
    SWAP(2, r2, x2, 0, 0); int32x4_t q_17 = VEOR3(q_13, qh_15, top_bit); \
    int32x4_t p_18 = vqdmulhq_s32(p_16, low); int32x4_t q_19 = vqdmulhq_s32(q_17, high); \
    t0 = vaddq_u32(c_1, step4); SWAP(3, r3, x3, 0, 0); int16x4_t n_20 = vaddhn_s32(p_18, low); \
    int16x8_t n0 = vaddhn_high_s32(n_20, q_19, high); SWAP(0, r0, x0, 1, 1); \
    uint32x4_t c_22 = vaddq_u32(t1, step4); uint32x4_t p_23 = vshrq_n_u32(t1, 16); SWAP(1, r1, x1, 1, 1); \
    uint32x4_t q_24 = vshrq_n_u32(c_22, 16); uint32x4_t p_25 = veorq_u32(t1, p_23); \
    uint32x4_t q_26 = veorq_u32(c_22, q_24); uint32x4_t p_27 = vmulq_u32(p_25, m1); SWAP(2, r2, x2, 1, 1); \
    uint32x4_t q_28 = vmulq_u32(q_26, m1); uint32x4_t ph_29 = vshrq_n_u32(p_27, 15); SWAP(3, r3, x3, 1, 1); \
    uint32x4_t qh_30 = vshrq_n_u32(q_28, 15); uint32x4_t p_31 = veorq_u32(p_27, ph_29); \
    uint32x4_t q_32 = veorq_u32(q_28, qh_30); uint32x4_t p_33 = vmulq_u32(p_31, m2); SWAP(0, r0, x0, 2, 2); \
    uint32x4_t q_34 = vmulq_u32(q_32, m2); uint32x4_t ph_35 = vshrq_n_u32(p_33, 15); SWAP(1, r1, x1, 2, 2); \
    uint32x4_t qh_36 = vshrq_n_u32(q_34, 15); int32x4_t p_37 = VEOR3(p_33, ph_35, top_bit); \
    int32x4_t q_38 = VEOR3(q_34, qh_36, top_bit); int32x4_t p_39 = vqdmulhq_s32(p_37, low); \
    SWAP(2, r2, x2, 2, 2); int32x4_t q_40 = vqdmulhq_s32(q_38, high); t1 = vaddq_u32(c_22, step4); \
    SWAP(3, r3, x3, 2, 2); int16x4_t n_41 = vaddhn_s32(p_39, low); \
    int16x8_t n1 = vaddhn_high_s32(n_41, q_40, high); vst1q_s16((int16_t *)(at + AHEAD * 64 + 0), n0); \
    vst1q_s16((int16_t *)(at + AHEAD * 64 + 16), n1); SWAP(0, r0, x0, 3, 3); \
    uint32x4_t c_43 = vaddq_u32(t2, step4); uint32x4_t p_44 = vshrq_n_u32(t2, 16); SWAP(1, r1, x1, 3, 3); \
    uint32x4_t q_45 = vshrq_n_u32(c_43, 16); uint32x4_t p_46 = veorq_u32(t2, p_44); SWAP(2, r2, x2, 3, 3); \
    uint32x4_t q_47 = veorq_u32(c_43, q_45); uint32x4_t p_48 = vmulq_u32(p_46, m1); \
    uint32x4_t q_49 = vmulq_u32(q_47, m1); uint32x4_t ph_50 = vshrq_n_u32(p_48, 15); SWAP(3, r3, x3, 3, 3); \
    uint32x4_t qh_51 = vshrq_n_u32(q_49, 15); uint32x4_t p_52 = veorq_u32(p_48, ph_50); SWAP(0, h0, x0, 4, 0); \
    uint32x4_t q_53 = veorq_u32(q_49, qh_51); uint32x4_t p_54 = vmulq_u32(p_52, m2); \
    uint32x4_t q_55 = vmulq_u32(q_53, m2); uint32x4_t ph_56 = vshrq_n_u32(p_54, 15); SWAP(1, h1, x1, 4, 0); \
    uint32x4_t qh_57 = vshrq_n_u32(q_55, 15); int32x4_t p_58 = VEOR3(p_54, ph_56, top_bit); \
    SWAP(2, h2, x2, 4, 0); int32x4_t q_59 = VEOR3(q_55, qh_57, top_bit); \
    int32x4_t p_60 = vqdmulhq_s32(p_58, low); int32x4_t q_61 = vqdmulhq_s32(q_59, high); \
    t2 = vaddq_u32(c_43, step4); SWAP(3, h3, x3, 4, 0); int16x4_t n_62 = vaddhn_s32(p_60, low); \
    int16x8_t n2 = vaddhn_high_s32(n_62, q_61, high); SWAP(0, h0, x0, 5, 1); \
    uint32x4_t c_64 = vaddq_u32(t3, step4); uint32x4_t p_65 = vshrq_n_u32(t3, 16); SWAP(1, h1, x1, 5, 1); \
    uint32x4_t q_66 = vshrq_n_u32(c_64, 16); uint32x4_t p_67 = veorq_u32(t3, p_65); \
    uint32x4_t q_68 = veorq_u32(c_64, q_66); uint32x4_t p_69 = vmulq_u32(p_67, m1); SWAP(2, h2, x2, 5, 1); \
    uint32x4_t q_70 = vmulq_u32(q_68, m1); uint32x4_t ph_71 = vshrq_n_u32(p_69, 15); SWAP(3, h3, x3, 5, 1); \
    uint32x4_t qh_72 = vshrq_n_u32(q_70, 15); uint32x4_t p_73 = veorq_u32(p_69, ph_71); \
    uint32x4_t q_74 = veorq_u32(q_70, qh_72); uint32x4_t p_75 = vmulq_u32(p_73, m2); SWAP(0, h0, x0, 6, 2); \
    uint32x4_t q_76 = vmulq_u32(q_74, m2); uint32x4_t ph_77 = vshrq_n_u32(p_75, 15); SWAP(1, h1, x1, 6, 2); \
    uint32x4_t qh_78 = vshrq_n_u32(q_76, 15); int32x4_t p_79 = VEOR3(p_75, ph_77, top_bit); \
    int32x4_t q_80 = VEOR3(q_76, qh_78, top_bit); int32x4_t p_81 = vqdmulhq_s32(p_79, low); \
    SWAP(2, h2, x2, 6, 2); int32x4_t q_82 = vqdmulhq_s32(q_80, high); t3 = vaddq_u32(c_64, step4); \
    SWAP(3, h3, x3, 6, 2); int16x4_t n_83 = vaddhn_s32(p_81, low); \
    int16x8_t n3 = vaddhn_high_s32(n_83, q_82, high); vst1q_s16((int16_t *)(at + AHEAD * 64 + 32), n2); \
    vst1q_s16((int16_t *)(at + AHEAD * 64 + 48), n3); SWAP(0, h0, x0, 7, 3); SWAP(1, h1, x1, 7, 3); \
    SWAP(2, h2, x2, 7, 3); SWAP(3, h3, x3, 7, 3); \
    low = vsubq_s32(low, eight); high = vsubq_s32(high, eight);                   \
    at += 64; top -= 8;                                                           \
    memcpy(s0, &x0, 8); memcpy(s1, &x1, 8); memcpy(s2, &x2, 8); memcpy(s3, &x3, 8); \
    s0 += 8; s1 += 8; s2 += 8; s3 += 8;                                           \
  } while (0)
  for (int i = (BATCHES - AHEAD) / 3; i; i--) {
    BATCH();
    BATCH();
    BATCH();
  }
  uint32x4_t jump = vdupq_n_u32((4 * 415 - READY) * STEP);
  t0 = vaddq_u32(t0, jump); t1 = vaddq_u32(t1, jump); t2 = vaddq_u32(t2, jump); t3 = vaddq_u32(t3, jump);
  low = vld1q_s32(RANGE_LOW); high = vld1q_s32(RANGE_HIGH);
  BATCH();
  BATCH();
  BATCH();
#define LEAVE(s, d) memset(s, 0, REST - READY); memcpy(s + REST - READY, decks + (d) * SHOE, CARDS - READY)
  LEAVE(s0, 0); LEAVE(s1, 1); LEAVE(s2, 2); LEAVE(s3, 3);
}

static __attribute__((noinline, cold)) void finish_shuffle(uint8_t *shoe) {
  uint32_t state;
  memcpy(&state, shoe + SEED, 4);
  shoe[UNFINISHED] = 0;
  state += READY * STEP;
  uint8_t rest[CARDS - READY];
  memcpy(rest, shoe + REST, sizeof rest);
  for (int left = CARDS - READY; left > 0; left--) {
    uint32_t r = state += STEP;
    r = (r ^ r >> 16) * 0x21f0aaad;
    r = (r ^ r >> 15) * 0x735a2d97;
    r ^= r >> 15;
    int at = (uint64_t)r * left >> 32;
    shoe[CARDS - left] = rest[at];
    rest[at] = rest[left - 1];
  }
}

INLINE uint64_t lane_mask(const Group *g) {
  V a = vpaddq_u8(vandq_u8(g[0].todo.v, BITS.v), vandq_u8(g[1].todo.v, BITS.v));
  V b = vpaddq_u8(vandq_u8(g[2].todo.v, BITS.v), vandq_u8(g[3].todo.v, BITS.v));
  a = vpaddq_u8(a, b);
  return vgetq_lane_u64(vreinterpretq_u64_u8(vpaddq_u8(a, a)), 0);
}

INLINE V bets(int8x8_t count, uint16x8_t pos, uint16x8_t end) {
  int16x8_t scaled = vmull_s8(count, vdup_n_s8(52)), left = vreinterpretq_s16_u16(vsubq_u16(end, pos));
  int16x8_t trues = vcvtq_s16_f16(vdivq_f16(vcvtq_f16_s16(scaled), vcvtq_f16_s16(left)));
  return vreinterpretq_u8_s16(vsraq_n_s16(trues, vmlsq_s16(scaled, trues, left), 15));
}

INLINE void deal(Group *g, const uint8_t *shoes) {
  int8x16_t held = vreinterpretq_s8_u8(g->count.v);
  V trues = vuzp1q_u8(bets(vget_low_s8(held), g->pos.v[0], g->last.v[0]), bets(vget_high_s8(held), g->pos.v[1], g->last.v[1]));
  V bet = vreinterpretq_u8_s8(vmaxq_s8(vreinterpretq_s8_u8(vsubq_u8(trues, N(1))), vdupq_n_s8(1)));
  g->bet.v = vandq_u8(bet, g->live.v);

  V r[16], t[16];
  for (int i = 0; i < 16; i += 4) {
    const volatile uint16_t *p = &g->pos.h[i];
    r[i] = vld1q_u8(shoes + p[0]);
    r[i + 1] = vld1q_u8(shoes + p[1]);
    r[i + 2] = vld1q_u8(shoes + p[2]);
    r[i + 3] = vld1q_u8(shoes + p[3]);
  }
#define STAGE(to, from) for (int i = 0; i < 8; i++) \
    to[2 * i] = vzip1q_u8(from[i], from[i + 8]), to[2 * i + 1] = vzip2q_u8(from[i], from[i + 8])
  STAGE(t, r); STAGE(r, t); STAGE(t, r); STAGE(r, t);
  for (int i = 0; i < 15; i++) g->cards[i].v = r[i];

  V up = r[5], hole = r[11], count = g->count.v;
  for (int i = 0; i < 12; i++) count = vaddq_u8(count, vqtbl1q_u8(HILO.v, r[i]));
  g->count.v = count;
  V natural = vceqq_u8(vaddq_u8(up, hole), vqtbl1q_u8(ACE11.v, vminq_u8(up, hole)));
  V rule = vornq_u8(up, vbicq_u8(g->live.v, natural));
  g->hard.v = vqtbl1q_u8(HARD_LIMITS.v, rule);
  g->soft.v = vqtbl1q_u8(SOFT_LIMITS.v, rule);
  g->splits.v = vqtbl1q_u8(SPLIT_RANKS.v, rule);
  g->doubles.v = vqtbl1q_u8(DOUBLE_HANDS.v, rule);
  V used = vandq_u8(g->live.v, N(12));
  g->pos.v[0] = vaddw_u8(g->pos.v[0], vget_low_u8(used));
  g->pos.v[1] = vaddw_high_u8(g->pos.v[1], used);
  g->extra_needed.v = g->extra_count.v = N(0);
}

typedef struct { V total, hard, drawing; } Hand;

enum { HARD_SCORE = 84 };
static const B TWO = {.b = {2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2}};

typedef float __attribute__((aligned(1))) F;

INLINE V four(const uint8_t *shoes, const uint16_t *p) {
#define CARDS_AT(i) *(const volatile F *)(shoes + p[i])
  float32x4_t x = vsetq_lane_f32(CARDS_AT(0), vdupq_n_f32(0), 0);
  x = vsetq_lane_f32(CARDS_AT(1), x, 1);
  x = vsetq_lane_f32(CARDS_AT(2), x, 2);
  return vreinterpretq_u8_f32(vsetq_lane_f32(CARDS_AT(3), x, 3));
}

INLINE Hand draw_three(Group *g, const uint8_t *shoes, V total, V drawing, V hard, V soft, V eleven, int gather) {
  V card[3];
  if (gather) {
    const uint16_t *p = g->pos.h;
    V x0 = four(shoes, p), x1 = four(shoes, p + 4), x2 = four(shoes, p + 8), x3 = four(shoes, p + 12);
    V e0 = vuzp1q_u8(x0, x1), e1 = vuzp1q_u8(x2, x3), o0 = vuzp2q_u8(x0, x1), o1 = vuzp2q_u8(x2, x3);
    card[0] = vuzp1q_u8(e0, e1);
    card[1] = vuzp1q_u8(o0, o1);
    card[2] = vuzp2q_u8(e0, e1);
  } else {
    for (int i = 0; i < 3; i++) card[i] = g->cards[12 + i].v;
  }
  V count = g->count.v, draws = N(0), is_hard = N(0);
  for (int i = 0; i < 3; i++) {
    draws = vaddq_u8(draws, drawing);
    V c = vandq_u8(card[i], drawing);
    total = vaddq_u8(total, c);
    eleven = vorrq_u8(eleven, vqtbl1q_u8(ACE11.v, c));
    count = vaddq_u8(count, vqtbl1q_u8(HILO.v, c));
    is_hard = vcgtq_u8(total, eleven);
    drawing = vcgtq_u8(vbslq_u8(is_hard, hard, soft), total);
  }
  g->pos.v[0] = vreinterpretq_u16_s16(vsubw_s8(vreinterpretq_s16_u16(g->pos.v[0]), vget_low_s8(vreinterpretq_s8_u8(draws))));
  g->pos.v[1] = vreinterpretq_u16_s16(vsubw_high_s8(vreinterpretq_s16_u16(g->pos.v[1]), vreinterpretq_s8_u8(draws)));
  g->count.v = count;
  g->total.v = total;
  g->is_hard.v = is_hard;
  return (Hand){total, is_hard, drawing};
}

INLINE uint64_t nibbles(V found) {
  uint16x8_t wide = vreinterpretq_u16_u8(found);
  return vget_lane_u64(vreinterpret_u64_u8(vmovn_u16(vsraq_n_u16(wide, wide, 4))), 0);
}

INLINE uint64_t play_seat(Group *half, int seat) {
  const uint8_t *first_shoe = shoes + (half - groups) * GROUP_SHOES;
  V found = N(0), two = *(const volatile V *)&TWO.v;
  for (int n = HALF - 1; n >= 0; n--) {
    Group *g = half + n;
    const uint8_t *base = first_shoe + n * GROUP_SHOES;
    V first = g->cards[seat].v, second = g->cards[seat + SEATS + 1].v;
    V total = vaddq_u8(first, second), eleven = vqtbl1q_u8(ACE11.v, vminq_u8(first, second));
    V is_hard = vcgtq_u8(total, eleven), natural = vceqq_u8(total, eleven);
    V bit = vqtbl2q_u8((uint8x16x2_t){{HAND_BITS[0].v, HAND_BITS[1].v}}, vmlaq_u8(total, eleven, two));
    V doubled = vtstq_u8(g->doubles.v, bit);
    V pair = vandq_u8(vceqq_u8(first, second), first);
    V split = vtstq_u8(g->splits.v, vqtbl1q_u8(RANK_BITS.v, pair));
    V special = vqaddq_u8(split, doubled);
    V hard = vqsubq_u8(g->hard.v, special), soft = vqsubq_u8(g->soft.v, special);
    V drawing = vcgtq_u8(vbslq_u8(is_hard, g->hard.v, g->soft.v), total);
    drawing = vorrq_u8(vbicq_u8(drawing, split), doubled);
    Hand h = draw_three(g, base, total, drawing, hard, soft, eleven, seat > 0);
    V short_of_cards = seat > 1 ? vbslq_u8(doubled, vceqq_u8(h.total, total), h.drawing) : h.drawing;
    V todo = vorrq_u8(split, short_of_cards);
    V bias = vbcaxq_u8(N(HARD_SCORE), N(HARD_SCORE ^ (HARD_SCORE + 20)), h.hard);
    V value = vmlaq_u8(bias, h.total, two), stake = vbslq_u8(doubled, N(4), vsubq_u8(two, natural));
    found = vsubq_u8(vaddq_u8(found, found), todo);
    g->split.v = split;
    g->result[seat].score.v = vsubq_u8(value, natural);
    g->result[seat].stake.v = stake;
  }
  return nibbles(found);
}

static __attribute__((noinline)) uint64_t play_dealer(Group *half) {
  const uint8_t *first_shoe = shoes + (half - groups) * GROUP_SHOES;
  V found = N(0), two = *(const volatile V *)&TWO.v;
  for (int n = HALF - 1; n >= 0; n--) {
    Group *g = half + n;
    const uint8_t *base = first_shoe + n * GROUP_SHOES;
    V first = g->cards[DEALER].v, second = g->cards[DEALER + SEATS + 1].v;
    V total = vaddq_u8(first, second), eleven = vqtbl1q_u8(ACE11.v, vminq_u8(first, second));
    V is_hard = vcgtq_u8(total, eleven), natural = vceqq_u8(total, eleven);
    V least = g->result[0].score.v;
    for (int i = 1; i < SEATS; i++) least = vminq_u8(least, g->result[i].score.v);
    V wanted = vandq_u8(vorrq_u8(vcgtq_u8(N(127), least), vtstq_u8(g->extra_needed.v, g->extra_needed.v)), g->live.v);
    V hard = vandq_u8(wanted, N(17)), soft = vandq_u8(wanted, N(7));
    Hand h = draw_three(g, base, total, vcgtq_u8(vbslq_u8(is_hard, hard, soft), total), hard, soft, eleven, 1);
    V bias = vbcaxq_u8(N(HARD_SCORE), N(HARD_SCORE ^ (HARD_SCORE + 20)), h.hard);
    V value = vmlaq_u8(bias, h.total, two);
    value = vreinterpretq_u8_s8(vmaxq_s8(vreinterpretq_s8_u8(value), vdupq_n_s8(HARD_SCORE + 2)));
    g->result[DEALER].score.v = vsubq_u8(value, natural);
    found = vsubq_u8(vaddq_u8(found, found), h.drawing);
  }
  return nibbles(found);
}

static __attribute__((noinline)) uint64_t seat0(Group *g) { return play_seat(g, 0); }
static __attribute__((noinline)) uint64_t seat1(Group *g) { return play_seat(g, 1); }
static __attribute__((noinline)) uint64_t seat2(Group *g) { return play_seat(g, 2); }
static __attribute__((noinline)) uint64_t seat3(Group *g) { return play_seat(g, 3); }
static __attribute__((noinline)) uint64_t seat4(Group *g) { return play_seat(g, 4); }

#ifdef __clang__
#define SELECT(which, a, b) (__builtin_unpredictable(which) ? (a) : (b))
#else
#define SELECT(which, a, b) (__builtin_expect_with_probability(which, 1, 0.5) ? (a) : (b))
#endif
#define DRAW_ONE(state)                                     \
  do {                                                      \
    size_t drew = states[state * 16 + *at];                 \
    at += state < FINISHED;                                 \
    state = SELECT(state < FINISHED, drew, state);          \
  } while (0)

INLINE unsigned count_cards(const uint8_t *from, int left) {
  unsigned count = 0;
  do {
    V c = vandq_u8(vqtbl1q_u8(HILO.v, vld1q_u8(from)), vcgtq_u8(N(left > 16 ? 16 : left), LANE.v));
    count += vaddvq_u8(c);
    from += 16;
    left -= 16;
  } while (UNLIKELY(left > 0));
  return count;
}

typedef struct { const uint8_t *at; Extra *end; size_t state, alive; } Played;

static __attribute__((noinline, cold)) Played play_out(uint8_t *shoe, const uint8_t *from, const uint8_t *states, size_t start,
                                                       size_t rank, size_t split, long limit, uint32_t lane, Extra *before, bool doubled) {
  for (;;) {
    const uint8_t *at = from, *opening = states + start * 16;
    Extra *end = before;
    size_t alive = 0, pending = 1 + split, splits = rank == 32 ? 0 : 2;
    for (;;) {
      size_t card = *at++, state = opening[card];
      if (card == rank && splits) {
        splits--;
        pending++;
        continue;
      }
      DRAW_ONE(state);
      DRAW_ONE(state);
      while (UNLIKELY(!(state & FINISHED))) DRAW_ONE(state);
      alive |= state;
      if (--pending) {
        *end++ = (Extra){lane, (uint32_t)state, 0};
        continue;
      }
      if (at - shoe > limit && shoe[UNFINISHED]) break;
      return (Played){at, end, state, alive};
    }
    finish_shuffle(shoe);
    if (from - shoe > READY) {
      from = shoe + READY;
      start += doubled ? DOUBLED : 0;
    }
  }
}

static __attribute__((noinline)) Extra *finish_hands(Group *half, uint64_t mask, size_t seat, Extra *end) {
  uint8_t *base0 = shoes + (half - groups) * GROUP_SHOES;
  long limit = seat ? READY : READY - 3;
  while (mask) {
    size_t bit = __builtin_ctzll(mask), lane = bit >> 2;
    Group *g = half + (bit & 3);
    mask &= mask - 1;
    uint8_t *base = base0 + (bit & 3) * GROUP_SHOES, *shoe = base + lane * SHOE;
    size_t split = g->split.b[lane], rank = g->cards[seat].b[lane] & split;
    size_t total = g->total.b[lane], soft = ~g->is_hard.b[lane] & SOFT;
    size_t plain = total + soft, start = ((rank + SPLIT) ^ plain) & split ^ plain;
    split &= 1;
    const uint8_t *states = next_states + g->cards[DEALER].b[lane] * (STATES * 16);
    const uint8_t *from = base + g->pos.h[lane], *opening = states + start * 16, *at = from + split;
    size_t same = SELECT(rank < 2, 32, rank);
    uint32_t id = (uint8_t *)g - (uint8_t *)groups + lane;

    size_t first = at[-1], second, state0, state = 0, alive = 0;
    Extra *next = end;
    if (UNLIKELY(first == same)) goto rare;
    state0 = states[(rank + SPLIT) * 16 + first];
    DRAW_ONE(state0);
    DRAW_ONE(state0);
    *end = (Extra){id, (uint32_t)state0, 0};
    second = *at;
    if (UNLIKELY(second == same)) goto rare;
    at++;
    state = opening[second];
    DRAW_ONE(state);
    DRAW_ONE(state);
    alive = state0 | state;
    if (UNLIKELY(!(state0 & state & FINISHED) | (at - shoe > limit))) {
    rare:;
      Played p = play_out(shoe, from, states, start, same, split, limit, id, end, g->result[seat].stake.b[lane] == 4);
      at = p.at;
      next = p.end;
      state = p.state;
      alive = p.alive;
    } else {
      next = end + split;
    }
    end = next;
    g->result[seat].score.b[lane] = state & 31 ? HARD_SCORE + 2 * (state & 31) : 255;
    g->result[seat].stake.b[lane] = 2 + (state >> 4 & 2);
    g->extra_count.b[lane] += count_cards(from, at - from);
    g->extra_needed.b[lane] |= alive & 31;
    g->pos.h[lane] = at - base;
  }
  return end;
}

static __attribute__((noinline)) void finish_dealer(Group *half, uint64_t mask) {
  uint8_t *base0 = shoes + (half - groups) * GROUP_SHOES;
  while (mask) {
    size_t bit = __builtin_ctzll(mask), lane = bit >> 2;
    Group *g = half + (bit & 3);
    mask &= mask - 1;
    uint8_t *base = base0 + (bit & 3) * GROUP_SHOES, *shoe = base + lane * SHOE;
    size_t start = g->total.b[lane] + (~g->is_hard.b[lane] & SOFT), state;
    const uint8_t *states = next_states, *from = base + g->pos.h[lane], *at;
    if (UNLIKELY(from - shoe > READY) && shoe[UNFINISHED]) {
      finish_shuffle(shoe);
      from = shoe + READY;
    }
  again:
    at = from;
    state = start;
    DRAW_ONE(state);
    DRAW_ONE(state);
    DRAW_ONE(state);
    while (UNLIKELY(!(state & FINISHED))) DRAW_ONE(state);
    if (UNLIKELY(at - shoe > READY) && shoe[UNFINISHED]) {
      finish_shuffle(shoe);
      goto again;
    }
    unsigned score = state & 31;
    g->result[DEALER].score.b[lane] = HARD_SCORE + 2 * (score ? score : 1);
    g->extra_count.b[lane] += count_cards(from, at - from);
    g->pos.h[lane] = at - base;
  }
}

static __attribute__((noinline)) Round play_round(void) {
  const uint8_t *from = shoes;
  for (Group *g = groups; g < groups + GROUPS; g++, from += GROUP_SHOES) deal(g, from);
  Extra *end = extra_hands + 1, *ends[SEATS + 1] = {extra_hands};
  uint64_t m[BLOCKS];
  for (int i = 0; i < BLOCKS; i++) m[i] = seat0(groups + i * HALF);
#define TURN(n)                                                 \
  for (int i = 0; i < BLOCKS; i++) {                            \
    end = finish_hands(groups + i * HALF, m[i], n - 1, end); \
    m[i] = seat##n(groups + i * HALF);                          \
  }                                                             \
  ends[n] = end - 1;
  TURN(1) TURN(2) TURN(3) TURN(4)
  for (int i = 0; i < BLOCKS; i++) {
    end = finish_hands(groups + i * HALF, m[i], 4, end);
    m[i] = play_dealer(groups + i * HALF);
  }
  ends[SEATS] = end - 1;
  for (int i = 0; i < BLOCKS; i++) finish_dealer(groups + i * HALF, m[i]);

  int32x4_t won[SEATS];
  for (int i = 0; i < SEATS; i++) won[i] = vdupq_n_s32(0);
  V played = N(0);
  for (Group *g = groups; g < groups + GROUPS; g++) {
    int8x16_t dealer = vreinterpretq_s8_u8(g->result[DEALER].score.v);
    int8x16_t bet = vreinterpretq_s8_u8(g->bet.v);
    for (int i = 0; i < SEATS; i++) {
      int8x16_t score = vreinterpretq_s8_u8(g->result[i].score.v);
      V sign = vsubq_u8(vcgtq_s8(dealer, score), vcgtq_s8(score, dealer));
      won[i] = vdotq_s32(won[i], bet, vreinterpretq_s8_u8(vmulq_u8(sign, g->result[i].stake.v)));
    }
    V live = g->live.v;
    g->count.v = vaddq_u8(g->count.v, g->extra_count.v);
    V open = vcombine_u8(vqshrn_n_u16(vqsubq_u16(g->last.v[0], g->pos.v[0]), 1), vqshrn_n_u16(vqsubq_u16(g->last.v[1], g->pos.v[1]), 1));
    open = vcgeq_u8(open, N(CUT / 2));
    V rounds = vaddq_u8(g->rounds.v, live);
    open = vandq_u8(vandq_u8(open, vtstq_u8(rounds, rounds)), live);
    played = vsubq_u8(played, live);
    g->live.v = open;
    g->rounds.v = rounds;
    g->todo.v = vbicq_u8(live, open);
  }
  Round result = {.played = vaddlvq_u8(played)};
  for (int i = 0; i < BLOCKS; i++) result.half[i] = lane_mask(groups + i * HALF);
  for (int i = 0; i < SEATS; i++) totals[i] += vaddlvq_s32(won[i]);
  int64_t sum = 0;
  for (Extra *e = extra_hands + 1; e < end; e++) {
    const uint8_t *g = (uint8_t *)groups + e->lane;
    unsigned score = HARD_SCORE + 2 * (e->hand & 31), dealer = g[offsetof(Group, result[DEALER].score)];
    int64_t win = (int64_t)g[offsetof(Group, bet)] << (e->hand >> 5 & 1);
    win = score == dealer ? 0 : win;
    sum += score < dealer ? -win : win;
    e->sum = sum;
  }
  for (int i = 0; i < SEATS; i++) totals[i] += 2 * (ends[i + 1]->sum - ends[i]->sum);
  return result;
}

static void start_four(uint32_t lanes, uint32_t *seed) {
  uint8_t *shoe[4];
  for (int i = 0; i < 4; i++) {
    unsigned lane = lanes >> (8 * i) & 255;
    Group *g = &groups[lane >> 4];
    g->pos.h[lane & 15] = (lane & 15) * SHOE;
    g->count.b[lane & 15] = 0;
    g->live.b[lane & 15] = g->rounds.b[lane & 15] = 255;
    shoe[i] = shoes + lane * SHOE;
  }
  shuffle_four(shoe[0], shoe[1], shoe[2], shoe[3], *seed);
  *seed += 4 * 415 * STEP;
}

static void fill(uint32_t *seed) {
  for (uint32_t i = 0, lanes = 0x03020100; i < LANES / 4; i++, lanes += 0x04040404) start_four(lanes, seed);
}

static void simulate(int64_t rounds, uint32_t seed, int64_t earnings[SEATS]) {
  build_next_states();
  for (int i = 0; i < LANES; i++) groups[i >> 4].last.h[i & 15] = (i & 15) * SHOE + CARDS;
  int64_t interval = rounds > 1000 ? rounds / 100 : 0, next = interval, played = 0;
#define PROGRESS()                                                    \
  while (interval && next <= played) {                                \
    fprintf(stderr, "\tProgress: %d%%\r", (int)(next * 100 / rounds)); \
    next += interval;                                                 \
  }
  prepare_shuffle(seed);
  if (rounds >= 2 * LANES * SHOE_ROUNDS) {
    uint64_t waiting[2] = {0, 0};
    fill(&seed);
    for (;;) {
      Round r = play_round();
      if (!r.played) break;
      played += r.played;
      PROGRESS();
      if (played + LANES * SHOE_ROUNDS > rounds) continue;
      waiting[0] |= r.half[0];
      waiting[1] |= r.half[1];
      for (int count = __builtin_popcountll(waiting[0]) + __builtin_popcountll(waiting[1]); count >= 4; count -= 4) {
        uint32_t lanes = 0;
        for (int i = 0; i < 4; i++) {
          uint64_t bits = waiting[0] ? waiting[0] : waiting[1], rest = bits & (bits - 1);
          lanes |= (uint32_t)(__builtin_ctzll(bits) + (waiting[0] ? 0 : 64)) << (8 * i);
          waiting[1] = waiting[0] ? waiting[1] : rest;
          waiting[0] = waiting[0] ? rest : 0;
        }
        start_four(lanes, &seed);
      }
    }
  }
  while (played < rounds) {
    int64_t saved[SEATS], batch = 0;
    memcpy(saved, totals, sizeof saved);
    fill(&seed);
    for (uint32_t n; (n = play_round().played);) batch += n;
    if (batch > rounds - played) {
      batch = rounds - played;
      memcpy(totals, saved, sizeof saved);
      int64_t left = batch;
      for (int i = 0; i < LANES; i++) {
        Group *g = &groups[i >> 4];
        int64_t limit = 255 - g->rounds.b[i & 15];
        if (limit > left) limit = left;
        left -= limit;
        g->rounds.b[i & 15] = limit;
        g->live.b[i & 15] = limit ? 255 : 0;
        g->count.b[i & 15] = 0;
        g->pos.h[i & 15] = (i & 15) * SHOE;
      }
      while (play_round().played) {}
    }
    played += batch;
    PROGRESS();
  }
  for (int i = 0; i < SEATS; i++) earnings[i] = totals[i] * BET_UNIT;
}
