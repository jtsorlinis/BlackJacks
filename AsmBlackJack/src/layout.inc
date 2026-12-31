.arch armv8.6-a+sha3+fp16

.set DECK_CARDS, 416
.set CUT_CARDS, 52
.set SEATS, 5
.set MAX_HANDS, 4
.set DEALER, 5
.set LANES, 128
.set GROUPS, LANES / 16
.set MAX_ROUNDS_PER_SHOE, 31
.set BET_UNIT, 5
.set STEP, 0x9e3779b9

// Each shoe is its cards, then its seed, whether its last 24 cards are still to
// be shuffled, and those cards. Until then their places in the shoe hold zeros.
.set SHOE_SIZE, 448
.set READY_CARDS, 392
.set SHOE_SEED, 416
.set SHOE_UNFINISHED, 420
.set SHOE_REST, 421

// A group of 16 tables, one byte per table unless noted. POS, END and LAST_DEAL
// are 16-bit offsets from the first shoe. CARDS holds the 12 dealt cards
// and the next three. RESULT is a score and a stake for each seat.
.set GROUP_SHIFT, 10
.set GROUP_SIZE, 1 << GROUP_SHIFT

.set CARDS, 0
.set HARD_LIMIT, 240
.set SOFT_LIMIT, 256
.set SPLITS, 272
.set DOUBLES, 288
.set COUNT, 304
.set NEEDED, 320
.set BET, 336
.set LIVE, 352
.set ROUNDS_LEFT, 368
.set POS, 384
.set END, 416
.set RESULT, 448
.set DEALER_VALUE, RESULT + 32 * DEALER
.set TODO, 640
.set SPLITTING, 656
.set TOTAL, 672
.set IS_SOFT, 688
.set EXTRA_NEEDED, 704
.set EXTRA_COUNT, 720
.set LAST_DEAL, 736

// A hand in progress is one number: its total with aces as 1, plus these.
// A finished hand is FINISHED plus its score, where a bust scores 0.
.set SOFT_STATE, 20
.set DOUBLED_STATE, 40
.set SPLIT_STATE, 80
.set STATES, 96
.set FINISHED, 0x80
.set FINISHED_DOUBLED, 0xa0

// A seat's score is HARD_SCORE plus twice what the hand is worth. As a signed
// byte that makes a total over 21 negative, so a bust loses to everything. A
// natural scores one more than 21.
.set HARD_SCORE, 84

.macro address reg, symbol
  adrp \reg, \symbol@PAGE
  add \reg, \reg, \symbol@PAGEOFF
.endm

// Names vector register \number for arithmetic (name) and for loads (q_name).
.macro vector name, number
  \name .req v\number
  q_\name .req q\number
.endm

.macro forget name
  .unreq \name
  .unreq q_\name
.endm

.macro save_registers
  stp x29, x30, [sp, #-160]!
  mov x29, sp
  stp x19, x20, [sp, #16]
  stp x21, x22, [sp, #32]
  stp x23, x24, [sp, #48]
  stp x25, x26, [sp, #64]
  stp x27, x28, [sp, #80]
  stp d8, d9, [sp, #96]
  stp d10, d11, [sp, #112]
  stp d12, d13, [sp, #128]
  stp d14, d15, [sp, #144]
.endm

.macro restore_registers
  ldp x19, x20, [sp, #16]
  ldp x21, x22, [sp, #32]
  ldp x23, x24, [sp, #48]
  ldp x25, x26, [sp, #64]
  ldp x27, x28, [sp, #80]
  ldp d8, d9, [sp, #96]
  ldp d10, d11, [sp, #112]
  ldp d12, d13, [sp, #128]
  ldp d14, d15, [sp, #144]
  ldp x29, x30, [sp], #160
.endm
