// Basic strategy, as small tables that one vector lookup can search, and the
// next-state table that finish_hands uses for one hand at a time.

.include "layout.inc"

.section __TEXT,__const
.p2align 6
.globl _hard_limits, _soft_limits, _split_ranks, _double_hands
.globl _rank_bits, _hilo, _hand_bits, _ace_eleven, _next_states

// The first four tables have one entry per dealer upcard, ace to ten. Entry 0
// is for the dealer's own hand. They must stay together and in this order,
// because the code loads them as one block.
.set SOFT_LIMITS, 16
.set DOUBLE_HANDS, 48
.set HAND_BITS, 96

// Draw to a hard total below this.
//    dealer   A   2   3   4   5   6   7   8   9  10
_hard_limits:
  .byte 17, 17, 13, 13, 12, 12, 12, 17, 17, 17, 17, 0, 0, 0, 0, 0

// Draw to a soft hand while its total, with aces as 1, is below this. So 8
// stands on soft 18, and 9 draws to it.
_soft_limits:
  .byte 7, 9, 8, 8, 8, 8, 8, 8, 8, 9, 9, 0, 0, 0, 0, 0

// Which pairs to split. Fives and tens are never split.
.set P2, 0x01
.set P3, 0x02
.set P4, 0x04
.set P6, 0x08
.set P7, 0x10
.set P8, 0x20
.set P9, 0x40
.set PA, 0x80

_split_ranks:
  .byte 0                                       // dealer's own hand
  .byte PA | P8                                 // ace
  .byte PA | P9 | P8 | P7 | P6 | P3 | P2        // 2
  .byte PA | P9 | P8 | P7 | P6 | P3 | P2        // 3
  .byte PA | P9 | P8 | P7 | P6 | P3 | P2        // 4
  .byte PA | P9 | P8 | P7 | P6 | P4 | P3 | P2   // 5
  .byte PA | P9 | P8 | P7 | P6 | P4 | P3 | P2   // 6
  .byte PA | P8 | P7 | P3 | P2                  // 7
  .byte PA | P9 | P8                            // 8
  .byte PA | P9 | P8                            // 9
  .byte PA | P8                                 // 10
  .byte 0, 0, 0, 0, 0

// Which hands to double: hard 9 to 11, and soft 13 to 18.
.set H9, 0x01
.set H10, 0x02
.set H11, 0x04
.set S13_14, 0x08
.set S15_16, 0x10
.set S17, 0x20
.set S18, 0x40

_double_hands:
  .byte 0                                              // dealer's own hand
  .byte 0                                              // ace
  .byte H11 | H10                                      // 2
  .byte H11 | H10 | H9 | S18 | S17                     // 3
  .byte H11 | H10 | H9 | S18 | S17 | S15_16            // 4
  .byte H11 | H10 | H9 | S18 | S17 | S15_16 | S13_14   // 5
  .byte H11 | H10 | H9 | S18 | S17 | S15_16 | S13_14   // 6
  .byte H11 | H10                                      // 7
  .byte H11 | H10                                      // 8
  .byte H11 | H10                                      // 9
  .byte H11                                            // 10
  .byte 0, 0, 0, 0, 0

// By card: its bit in _split_ranks, then what it adds to the running count.
_rank_bits:
  .byte 0, PA, P2, P3, P4, 0, P6, P7, P8, P9, 0, 0, 0, 0, 0, 0
_hilo:
  .byte 0, -1, 1, 1, 1, 1, 1, 0, 0, 0, -1, 0, 0, 0, 0, 0

// By hand: its bit in _double_hands. A hard hand is at its total, and a soft
// one at SOFT_STATE plus its total with aces as 1.
_hand_bits:
  .byte 0, 0, 0, 0, 0, 0, 0, 0, 0, H9, H10, H11, 0, 0, 0, 0
  .byte 0, 0, 0, 0, 0, 0, 0, 0, 0, S13_14, S13_14, S15_16, S15_16, S17, S18, 0

_ace_eleven:
  .byte 0, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0

// _next_states[upcard][state][card] is the state a hand moves to when it gets
// that card. The states are described in layout.inc. The assembler works out
// the whole table. The spare space at the end is for draw_one, which also looks
// up hands that have finished and then ignores the answer.

// Sets NEXT for a hand of START, counting aces as 1, that gets CARD.
.macro next_state hard, soft, doubles
  .set SUM, START + CARD
  .set ACE, HAS_ACE
  .if CARD == 1
  .set ACE, 1
  .endif
  .if SUM > 11
  .set ACE, 0
  .endif
  .set LIMIT, \hard
  .set VALUE, SUM
  .if SUM > 21
  .set VALUE, 0
  .endif
  .if ACE
  .set LIMIT, \soft
  .set VALUE, SUM + 10
  .endif

  .set BIT, 0
  .if ACE
  .irp pair, 3, 4
  .if SUM == \pair
  .set BIT, S13_14
  .endif
  .endr
  .irp pair, 5, 6
  .if SUM == \pair
  .set BIT, S15_16
  .endif
  .endr
  .if SUM == 7
  .set BIT, S17
  .endif
  .if SUM == 8
  .set BIT, S18
  .endif
  .else
  .irp ten, 9, 10, 11
  .if SUM == \ten
  .set BIT, H\ten
  .endif
  .endr
  .endif

  // A doubled hand gets one card, and so does a split ace. Other split hands
  // may double. Anything else draws below its limit.
  .set NEXT, VALUE + FINISHED
  .set MAY_DRAW, 1
  .if KIND == DOUBLED_STATE
  .set NEXT, VALUE + FINISHED_DOUBLED
  .set MAY_DRAW, 0
  .endif
  .if KIND == SPLIT_STATE
  .if START == 0
  .set NEXT, FINISHED
  .set MAY_DRAW, 0
  .elseif START == 1
  .set MAY_DRAW, 0
  .elseif BIT & (\doubles)
  .set NEXT, SUM + ACE * SOFT_STATE + DOUBLED_STATE
  .set MAY_DRAW, 0
  .endif
  .endif
  .if MAY_DRAW
  .if SUM < LIMIT
  .set NEXT, SUM + ACE * SOFT_STATE
  .endif
  .endif
.endm

.macro next_states hard, soft, doubles
  .set STATE, 0
  .rept STATES
  .set KIND, 0
  .if STATE >= DOUBLED_STATE
  .set KIND, DOUBLED_STATE
  .endif
  .if STATE >= SPLIT_STATE
  .set KIND, SPLIT_STATE
  .endif
  .set START, STATE - KIND
  .set HAS_ACE, 0
  .if KIND == SPLIT_STATE
  .if START == 1
  .set HAS_ACE, 1
  .endif
  .elseif START > SOFT_STATE
  .set START, START - SOFT_STATE
  .set HAS_ACE, 1
  .endif
  .set CARD, 0
  .rept 16
  next_state \hard, \soft, \doubles
  .byte NEXT
  .set CARD, CARD + 1
  .endr
  .set STATE, STATE + 1
  .endr
.endm

.p2align 7
_next_states:
  next_states 17, 7, 0
  next_states 17, 9, 0
  next_states 13, 8, H11|H10
  next_states 13, 8, H11|H10|H9|S18|S17
  next_states 12, 8, H11|H10|H9|S18|S17|S15_16
  next_states 12, 8, H11|H10|H9|S18|S17|S15_16|S13_14
  next_states 12, 8, H11|H10|H9|S18|S17|S15_16|S13_14
  next_states 17, 8, H11|H10
  next_states 17, 8, H11|H10
  next_states 17, 9, H11|H10
  next_states 17, 9, H11
  .zero 4096
