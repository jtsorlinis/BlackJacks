.include "layout.inc"

groups .req x19
shoes .req x20
extras_end .req x21
seat_ends .req x28
todo_a .req x22
todo_b .req x23
seat_offset .req x25
seat_offset_w .req w25
group .req x26
groups_left .req w27

vector k_one, 20
vector k_two, 21
vector k_four, 22
vector k_hard_score, 23
vector k_eleven, 24
vector k_soft_score, 25
vector k_hilo, 26
vector k_ace_eleven, 27
vector k_rank_bits, 28
vector k_hand_bits, 29
vector k_hand_bits_soft, 30
vector k_lanes, 31

.macro next_group label
  add group, group, #GROUP_SIZE
  subs groups_left, groups_left, #1
  b.ne \label
.endm

// ---------------------------------------------------------------- Dealing

.macro true_counts part, out
  .if \part
  smull2 v0.8h, v16.16b, v17.16b
  ldr q1, [group, #(END + 16)]
  ldr q2, [group, #(POS + 16)]
  .else
  smull v0.8h, v16.8b, v17.8b
  ldr q1, [group, #END]
  ldr q2, [group, #POS]
  .endif
  sub v1.8h, v1.8h, v2.8h
  scvtf v2.8h, v0.8h
  scvtf v3.8h, v1.8h
  fdiv v2.8h, v2.8h, v3.8h
  fcvtzs v\out\().8h, v2.8h
  mls v0.8h, v\out\().8h, v1.8h
  ssra v\out\().8h, v0.8h, #15
.endm

.macro load_lane at
  ldrh w9, [group, #(POS + 2 * \at)]
  ldr q\at, [shoes, x9]
.endm

.macro zip_rows a, b, lo, hi
  zip1 v\lo\().16b, v\a\().16b, v\b\().16b
  zip2 v\hi\().16b, v\a\().16b, v\b\().16b
.endm

.macro zip_pair from, to, i
  zip_rows %(\from + \i), %(\from + \i + 8), %(\to + 2 * \i), %(\to + 2 * \i + 1)
.endm

.macro zip_stage from, to
  zip_pair \from, \to, 0
  zip_pair \from, \to, 1
  zip_pair \from, \to, 2
  zip_pair \from, \to, 3
  zip_pair \from, \to, 4
  zip_pair \from, \to, 5
  zip_pair \from, \to, 6
  zip_pair \from, \to, 7
.endm

.macro count_row row
  tbl v\row\().16b, {v30.16b}, v\row\().16b
  add v31.16b, v31.16b, v\row\().16b
.endm

.macro save_registers_and_groups
  save_registers
  address groups, _groups
  address shoes, _shoes
  address extras_end, extra_hands
  add extras_end, extras_end, #16
  address seat_ends, extras_by_seat
.endm

// ---------------------------------------------------------------- Playing

.macro gather4 to, first
  ldr x2, [group, #(POS + 2 * \first)]
  and x3, x2, #0xffff
  ubfx x4, x2, #16, #16
  ubfx x5, x2, #32, #16
  lsr x2, x2, #48
  ldr w3, [shoes, x3]
  ldr w4, [shoes, x4]
  ldr w5, [shoes, x5]
  ldr w2, [shoes, x2]
  orr x3, x3, x4, lsl #32
  orr x5, x5, x2, lsl #32
  fmov d\to, x3
  ins v\to\().d[1], x5
.endm

.macro limit_and_compare
  mov drawing.16b, hard.16b
  bit drawing.16b, soft.16b, is_soft.16b
  cmhi drawing.16b, drawing.16b, total.16b
.endm

.macro draw card, step
  and \card\().16b, \card\().16b, drawing.16b
  .if \step == 0
  mov draws.16b, drawing.16b
  .else
  add draws.16b, draws.16b, drawing.16b
  .endif
  tbl tmp.16b, {k_ace_eleven.16b}, \card\().16b
  add total.16b, total.16b, \card\().16b
  orr eleven.16b, eleven.16b, tmp.16b
  tbl tmp.16b, {k_hilo.16b}, \card\().16b
  cmhs is_soft.16b, eleven.16b, total.16b
  add count.16b, count.16b, tmp.16b
  limit_and_compare
.endm

// Draws up to three cards per hand. The next cards are in v12-v15, four lanes
// each, or already in rows 12 to 14 for the first seat.
.macro draw_three gathered
  .if \gathered
  uzp1 card1.16b, v12.16b, v13.16b
  uzp1 card2.16b, v14.16b, v15.16b
  uzp2 v12.16b, v12.16b, v13.16b
  uzp2 v14.16b, v14.16b, v15.16b
  uzp2 card3.16b, card1.16b, card2.16b
  uzp1 card1.16b, card1.16b, card2.16b
  uzp1 card2.16b, v12.16b, v14.16b
  .else
  ldp q_card1, q_card2, [group, #(CARDS + 192)]
  ldr q_card3, [group, #(CARDS + 224)]
  .endif
  ldr q_count, [group, #COUNT]
  draw card1, 0
  draw card2, 1
  draw card3, 2
  ldp q12, q13, [group, #POS]
  ssubw v12.8h, v12.8h, draws.8b
  ssubw2 v13.8h, v13.8h, draws.16b
  str q_count, [group, #COUNT]
  stp q12, q13, [group, #POS]
  mov value.16b, is_soft.16b
  bsl value.16b, k_soft_score.16b, k_hard_score.16b
  mla value.16b, total.16b, k_two.16b
.endm

// Adds a group's unfinished hands to v31, and moves to the group before it.
.macro next_unfinished from, label
  add v31.16b, v31.16b, v31.16b
  sub group, group, #GROUP_SIZE
  sub v31.16b, v31.16b, \from\().16b
  subs groups_left, groups_left, #1
  b.ne \label
.endm

// Returns the hands to finish, as four bits per lane, one for each group.
.macro hands_to_finish
  usra v31.8h, v31.8h, #4
  xtn v31.8b, v31.8h
  fmov x0, d31
.endm

vector first, 0
vector second, 1
vector hard, 2
vector soft, 3
vector splitting, 4
vector doubled, 5
vector total, 6
vector aces, 7
vector eleven, 8
vector natural, 9
vector tmp, 10
vector drawing, 11
vector count, 0
vector is_soft, 1
vector draws, 7
vector card1, 16
vector card2, 17
vector card3, 18
vector alive, 19
vector value, 14
vector stake, 15
vector needed, 16
vector todo, 17

.macro play_seat seat
.p2align 6
play_seat_\seat\():
  add group, x0, #(3 * GROUP_SIZE)
  movi v31.2d, #0
  mov groups_left, #(GROUPS / 2)
1:
  ldr q_first, [group, #(CARDS + 16 * \seat)]
  ldr q_second, [group, #(CARDS + 16 * (\seat + SEATS + 1))]
  .if \seat
  gather4 12, 0
  gather4 13, 4
  .endif
  ldp q_hard, q_soft, [group, #HARD_LIMIT]
  ldp q_splitting, q_doubled, [group, #SPLITS]
  add total.16b, first.16b, second.16b
  umin aces.16b, first.16b, second.16b
  cmeq aces.16b, aces.16b, k_one.16b
  cmeq tmp.16b, first.16b, second.16b
  and eleven.16b, aces.16b, k_eleven.16b
  and tmp.16b, tmp.16b, first.16b
  mov drawing.16b, total.16b
  mla drawing.16b, eleven.16b, k_two.16b
  tbl tmp.16b, {k_rank_bits.16b}, tmp.16b
  tbl drawing.16b, {k_hand_bits.16b, k_hand_bits_soft.16b}, drawing.16b
  cmtst splitting.16b, splitting.16b, tmp.16b
  cmtst doubled.16b, doubled.16b, drawing.16b
  .if \seat
  gather4 14, 8
  gather4 15, 12
  .endif
  cmeq natural.16b, total.16b, eleven.16b
  orr tmp.16b, splitting.16b, doubled.16b
  bic hard.16b, hard.16b, tmp.16b
  bic soft.16b, soft.16b, tmp.16b
  mov drawing.16b, hard.16b
  bit drawing.16b, soft.16b, aces.16b
  cmhi drawing.16b, drawing.16b, total.16b
  orr drawing.16b, drawing.16b, doubled.16b
  draw_three \seat
  orr todo.16b, splitting.16b, drawing.16b
  stp q_total, q_is_soft, [group, #TOTAL]
  bsl doubled.16b, k_four.16b, k_two.16b
  str q_splitting, [group, #SPLITTING]
  sub value.16b, value.16b, natural.16b
  sub stake.16b, doubled.16b, natural.16b
  stp q_value, q_stake, [group, #(RESULT + 32 * \seat)]
  next_unfinished todo, 1b
  hands_to_finish
  ret
.endm

.macro empty_shoes n
  .altmacro
  empty_shoes_in %(17 + \n), \n
  .noaltmacro
.endm

.macro empty_shoes_in to, n
  ldr q\to, [groups, #(TODO + \n * GROUP_SIZE)]
  and v\to\().16b, v\to\().16b, v31.16b
.endm

.macro half_address half
  mov x0, groups
  .if \half
  add x0, x0, #(GROUPS / 2 * GROUP_SIZE)
  .endif
.endm

.macro play_half play, half, todo
  half_address \half
  bl \play
  mov \todo, x0
.endm

.macro finish_half finish, half, todo, seat
  mov x1, \todo
  half_address \half
  mov seat_offset, #(16 * \seat)
  cbz \todo, 9f
  bl \finish
9:
.endm

.macro finish_then_play seat, next
  finish_half finish_hands, 0, todo_a, \seat
  play_half play_seat_\next\(), 0, todo_a
  finish_half finish_hands, 1, todo_b, \seat
  str extras_end, [seat_ends, #(8 * \seat)]
  play_half play_seat_\next\(), 1, todo_b
.endm

.section __TEXT,__const
.p2align 4
lane_bits:
  .byte 1, 2, 4, 8, 16, 32, 64, 128, 1, 2, 4, 8, 16, 32, 64, 128
lane_numbers:
  .byte 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15

.zerofill __DATA,__bss,_groups,GROUPS * GROUP_SIZE,7
.zerofill __DATA,__bss,_shoes,LANES * SHOE_SIZE + 256,7
.zerofill __DATA,__bss,extra_hands,LANES * (SEATS * MAX_HANDS + 1) * 16 + 32,6
.zerofill __DATA,__bss,extras_by_seat,8 * SEATS,3
.zerofill __DATA,__bss,_earnings,8 * SEATS,3
.globl _groups, _shoes, _earnings

// Returns the number of tables that played in w0, and a mask of the tables
// whose shoe ran out in x1 (tables 0-63) and x2 (64-127).
.text
.globl _play_round
.p2align 6
_play_round:
  save_registers_and_groups
  mov group, groups
  mov groups_left, #GROUPS
.p2align 6
deal_group:
  ldr q16, [group, #COUNT]
  movi v17.16b, #52
  true_counts 0, 6
  true_counts 1, 7
  ldr q18, [group, #LIVE]
  movi v19.16b, #1
  uzp1 v6.16b, v6.16b, v7.16b
  sub v6.16b, v6.16b, v19.16b
  smax v6.16b, v6.16b, v19.16b
  and v6.16b, v6.16b, v18.16b
  str q6, [group, #BET]
  .irp at, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15
  load_lane \at
  .endr
  .altmacro
  zip_stage 0, 16
  zip_stage 16, 0
  zip_stage 0, 16
  zip_stage 16, 0
  .noaltmacro
  stp q0, q1, [group, #CARDS]
  stp q2, q3, [group, #(CARDS + 32)]
  stp q4, q5, [group, #(CARDS + 64)]
  stp q6, q7, [group, #(CARDS + 96)]
  stp q8, q9, [group, #(CARDS + 128)]
  stp q10, q11, [group, #(CARDS + 160)]
  stp q12, q13, [group, #(CARDS + 192)]
  str q14, [group, #(CARDS + 224)]

  movi v16.16b, #1
  movi v17.16b, #11
  movi v18.16b, #12
  ldr q19, [group, #LIVE]
  address x17, _hilo
  ldr q30, [x17]
  ldr q31, [group, #COUNT]
  umin v20.16b, v5.16b, v11.16b
  add v21.16b, v5.16b, v11.16b
  cmeq v20.16b, v20.16b, v16.16b
  and v20.16b, v20.16b, v17.16b
  cmeq v20.16b, v21.16b, v20.16b
  bic v20.16b, v19.16b, v20.16b
  orn v20.16b, v5.16b, v20.16b
  and v18.16b, v18.16b, v19.16b
  address x17, _hard_limits
  ldp q22, q23, [x17]
  ldp q24, q25, [x17, #32]
  tbl v22.16b, {v22.16b}, v20.16b
  tbl v23.16b, {v23.16b}, v20.16b
  tbl v24.16b, {v24.16b}, v20.16b
  tbl v25.16b, {v25.16b}, v20.16b
  stp q22, q23, [group, #HARD_LIMIT]
  stp q24, q25, [group, #SPLITS]
  .irp row, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11
  count_row \row
  .endr
  ldp q26, q27, [group, #POS]
  uaddw v26.8h, v26.8h, v18.8b
  uaddw2 v27.8h, v27.8h, v18.16b
  stp q26, q27, [group, #POS]
  movi v28.2d, #0
  stp q31, q28, [group, #COUNT]
  stp q28, q28, [group, #EXTRA_NEEDED]
  next_group deal_group

  movi k_one.16b, #1
  movi k_two.16b, #2
  movi k_four.16b, #4
  movi k_hard_score.16b, #HARD_SCORE
  movi k_eleven.16b, #11
  movi k_soft_score.16b, #(HARD_SCORE + 20)
  address x16, _hilo
  ldr q_k_hilo, [x16]
  address x16, _ace_eleven
  ldr q_k_ace_eleven, [x16]
  address x16, _rank_bits
  ldr q_k_rank_bits, [x16]
  address x16, _hand_bits
  ldp q_k_hand_bits, q_k_hand_bits_soft, [x16]

  play_half play_seat_0, 0, todo_a
  play_half play_seat_0, 1, todo_b
  finish_then_play 0, 1
  finish_then_play 1, 2
  finish_then_play 2, 3
  finish_then_play 3, 4
  finish_half finish_hands, 0, todo_a, 4
  play_half play_dealer, 0, todo_a
  finish_half finish_hands, 1, todo_b, 4
  str extras_end, [seat_ends, #(8 * 4)]
  play_half play_dealer, 1, todo_b
  finish_half finish_dealer, 0, todo_a, 5
  finish_half finish_dealer, 1, todo_b, 5

  .irp seat, 0, 1, 2, 3, 4, 5
  movi v\seat\().2d, #0
  .endr
  address x9, lane_bits
  ldr q31, [x9]
  mov group, groups
  mov groups_left, #GROUPS
settle_group:
  ldr q16, [group, #DEALER_VALUE]
  ldr q17, [group, #BET]
  .irp seat, 0, 1, 2, 3, 4
  ldp q18, q19, [group, #(RESULT + 32 * \seat)]
  cmgt v20.16b, v18.16b, v16.16b
  cmgt v21.16b, v16.16b, v18.16b
  sub v20.16b, v21.16b, v20.16b
  mul v20.16b, v20.16b, v19.16b
  sdot v\seat\().4s, v17.16b, v20.16b
  .endr
  ldr q18, [group, #COUNT]
  ldr q19, [group, #EXTRA_COUNT]
  ldp q20, q21, [group, #LIVE]
  ldp q22, q23, [group, #POS]
  ldp q24, q25, [group, #LAST_DEAL]
  add v18.16b, v18.16b, v19.16b
  cmhs v24.8h, v24.8h, v22.8h
  cmhs v25.8h, v25.8h, v23.8h
  add v21.16b, v21.16b, v20.16b
  uzp1 v24.16b, v24.16b, v25.16b
  cmtst v26.16b, v21.16b, v21.16b
  and v24.16b, v24.16b, v20.16b
  sub v5.16b, v5.16b, v20.16b
  and v24.16b, v24.16b, v26.16b
  bic v20.16b, v20.16b, v24.16b
  str q18, [group, #COUNT]
  stp q24, q21, [group, #LIVE]
  str q20, [group, #TODO]
  next_group settle_group

  addv b5, v5.16b
  umov w0, v5.b[0]
  .irp n, 0, 1, 2, 3, 4, 5, 6, 7
  empty_shoes \n
  .endr
  addp v17.16b, v17.16b, v18.16b
  addp v19.16b, v19.16b, v20.16b
  addp v21.16b, v21.16b, v22.16b
  addp v23.16b, v23.16b, v24.16b
  addp v17.16b, v17.16b, v19.16b
  addp v21.16b, v21.16b, v23.16b
  addp v17.16b, v17.16b, v21.16b
  fmov x1, d17
  mov x2, v17.d[1]

  // Settle the other hands of each split. Each entry's hand is replaced by the
  // total won so far, so a seat's share is the difference between two entries.
  address x12, extra_hands
  add x12, x12, #16
  mov x15, #0
  cmp x12, extras_end
  b.eq 2f
1:
  ldr x9, [x12]
  ldr w3, [x12, #8]
  ldrb w4, [x9, #DEALER_VALUE]
  ldrb w5, [x9, #BET]
  and w6, w3, #31
  lsl w6, w6, #1
  add w6, w6, #HARD_SCORE
  ubfx w7, w3, #5, #1
  lsl w7, w5, w7
  cmp w6, w4
  csel x7, x7, xzr, ne
  cneg x7, x7, lo
  add x15, x15, x7
  str x15, [x12, #8]
  add x12, x12, #16
  cmp x12, extras_end
  b.ne 1b
2:
  address x11, _earnings
  mov x15, #0
  .irp seat, 0, 1, 2, 3, 4
  ldr x13, [seat_ends, #(8 * \seat)]
  saddlv d\seat, v\seat\().4s
  ldur x13, [x13, #-8]
  ldr x14, [x11, #(8 * \seat)]
  fmov x10, d\seat
  sub x9, x13, x15
  add x14, x14, x10
  mov x15, x13
  add x14, x14, x9, lsl #1
  str x14, [x11, #(8 * \seat)]
  .endr
  restore_registers
  ret

play_seat 0
play_seat 1
play_seat 2
play_seat 3
play_seat 4

.p2align 6
play_dealer:
  add group, x0, #(3 * GROUP_SIZE)
  movi v31.2d, #0
  mov groups_left, #(GROUPS / 2)
1:
  ldr q_first, [group, #(CARDS + 16 * DEALER)]
  ldr q_second, [group, #(CARDS + 16 * (DEALER + SEATS + 1))]
  gather4 12, 0
  gather4 13, 4
  gather4 14, 8
  gather4 15, 12
  ldr q_doubled, [group, #RESULT]
  ldr q_hard, [group, #(RESULT + 32)]
  ldr q_soft, [group, #(RESULT + 64)]
  ldr q_total, [group, #(RESULT + 96)]
  ldr q_aces, [group, #(RESULT + 128)]
  umin v5.16b, v5.16b, v2.16b
  umin v3.16b, v3.16b, v6.16b
  umin v5.16b, v5.16b, v7.16b
  umin v5.16b, v5.16b, v3.16b
  movi v2.16b, #127
  cmhi doubled.16b, v2.16b, doubled.16b
  ldr q_tmp, [group, #EXTRA_NEEDED]
  cmtst tmp.16b, tmp.16b, tmp.16b
  ldr q_splitting, [group, #LIVE]
  movi hard.16b, #17
  movi soft.16b, #7
  add total.16b, first.16b, second.16b
  umin aces.16b, first.16b, second.16b
  orr doubled.16b, doubled.16b, tmp.16b
  cmeq aces.16b, aces.16b, k_one.16b
  and eleven.16b, aces.16b, k_eleven.16b
  and doubled.16b, doubled.16b, splitting.16b
  cmeq natural.16b, total.16b, eleven.16b
  and hard.16b, hard.16b, doubled.16b
  and soft.16b, soft.16b, doubled.16b
  mov drawing.16b, hard.16b
  bit drawing.16b, soft.16b, aces.16b
  cmhi drawing.16b, drawing.16b, total.16b
  draw_three 1
  movi tmp.16b, #(HARD_SCORE + 2)
  smax value.16b, value.16b, tmp.16b
  stp q_total, q_is_soft, [group, #TOTAL]
  sub value.16b, value.16b, natural.16b
  str q_value, [group, #DEALER_VALUE]
  next_unfinished drawing, 1b
  hands_to_finish
  ret

// ---------------------------------------------------------------- Finishing

.unreq group
.unreq groups_left

to_finish .req x1
half .req x2
lane .req x3
card_at .req x4
first_at .req x5
states .req x6
state .req w7
opening .req x8
pending .req w9
splits_left .req w10
first_card .req w10
first_card_x .req x10
same_rank .req w0
second_card .req w24
second_card_x .req x24
rank .req w11
any_alive .req w12
card .req w13
card_x .req x13
temp .req w14
temp_x .req x14
other .req w15
other_x .req x15
lane_words .req x16
all_states .req x17
extras_start .req x26
end .req w27

.macro draw_one hand
  ldrb card, [card_at]
  add temp, card, \hand, lsl #4
  ldrb temp, [states, temp_x]
  tst \hand, #FINISHED
  csel \hand, \hand, temp, ne
  cinc card_at, card_at, eq
.endm

.macro next_lane_to_finish
  rbit card_x, to_finish
  clz card_x, card_x
  sub temp_x, to_finish, #1
  and to_finish, to_finish, temp_x
  and temp, card, #3
  lsr card, card, #2
  add temp_x, half, temp_x, lsl #GROUP_SHIFT
  add lane, temp_x, card_x
  add lane_words, lane, card_x
  ldrh temp, [lane_words, #POS]
  ldrb state, [lane, #TOTAL]
  ldrb other, [lane, #IS_SOFT]
  ldrh end, [lane_words, #END]
  add first_at, shoes, temp_x
  cmp other, #0
  add card, state, #SOFT_STATE
  csel state, card, state, ne
.endm

// Adds up what the cards from first_at to card_at do to the running count.
.macro count_cards
  sub temp_x, card_at, first_at
  ldrb card, [lane, #EXTRA_COUNT]
7:
  ldr q0, [first_at], #16
  dup v1.16b, temp
  tbl v0.16b, {k_hilo.16b}, v0.16b
  cmhi v1.16b, v1.16b, k_lanes.16b
  and v0.16b, v0.16b, v1.16b
  addv b0, v0.16b
  umov other, v0.b[0]
  add card, card, other
  subs temp, temp, #16
  b.gt 7b
  strb card, [lane, #EXTRA_COUNT]
.endm

.macro call_finish_shuffle
  stp x0, x1, [sp, #-96]!
  stp x2, x3, [sp, #16]
  stp x4, x5, [sp, #32]
  stp x6, x7, [sp, #48]
  stp x8, x16, [sp, #64]
  stp x17, x30, [sp, #80]
  add x0, shoes, w27, uxtw
  sub x0, x0, #DECK_CARDS
  bl _finish_shuffle
  ldp x2, x3, [sp, #16]
  ldp x4, x5, [sp, #32]
  ldp x6, x7, [sp, #48]
  ldp x8, x16, [sp, #64]
  ldp x17, x30, [sp, #80]
  ldp x0, x1, [sp], #96
.endm

.p2align 6
finish_hands:
  address all_states, lane_numbers
  ldr q_k_lanes, [all_states]
  address all_states, _next_states
  mov half, x0
next_lane:
  next_lane_to_finish
  ldrb other, [lane, #SPLITTING]
  ldrb rank, [lane, seat_offset]
  ldrb card, [lane, #(CARDS + 16 * DEALER)]
  and rank, rank, other
  tst other, #1
  add temp, rank, #SPLIT_STATE
  add card, card, card, lsl #1
  csel state, state, temp, eq
  add states, all_states, card_x, lsl #9
  cset pending, ne
  add opening, states, w7, uxtw #4
  add temp_x, states, temp_x, lsl #4
  mov w0, #32
  cmp rank, #2
  csel same_rank, w0, rank, lo
  mov extras_start, extras_end

  // The first hand of a split. Any other hand gets a finished one here.
  add card_at, first_at, x9
  ldurb first_card, [card_at, #-1]
  cmp first_card, same_rank
  b.eq play_lane
  ldrb any_alive, [temp_x, first_card_x]
  draw_one any_alive
  draw_one any_alive

  // The second hand, or the only one.
  ldrb second_card, [card_at], #1
  cmp second_card, same_rank
  b.eq play_lane
  ldrb state, [opening, second_card_x]
  draw_one state
  draw_one state
  and temp, any_alive, state
  tbz temp, #7, play_lane
  stp lane, x12, [extras_end]
  add extras_end, extras_end, x9, lsl #4
  orr any_alive, any_alive, state

last_hand:
  add other_x, lane, seat_offset, lsl #1
  ands temp, state, #31
  lsr card, state, #4
  lsl temp, temp, #1
  add temp, temp, #HARD_SCORE
  csinv temp, temp, wzr, ne
  strb temp, [other_x, #RESULT]
  and card, card, #2
  add card, card, #2
  strb card, [other_x, #(RESULT + 16)]
  sub temp_x, card_at, shoes
  add other, temp, #(DECK_CARDS - READY_CARDS + 12)
  add card, seat_offset_w, seat_offset_w, lsl #1
  sub other, other, card, lsr #4
  cmp other, end
  b.hi check_shoe
shoe_ready:
  sub temp_x, card_at, shoes
  strh temp, [lane_words, #POS]
  count_cards
  ldrb card, [lane, #EXTRA_NEEDED]
  and any_alive, any_alive, #31
  orr card, card, any_alive
  strb card, [lane, #EXTRA_NEEDED]
  cbnz to_finish, next_lane
  ret

// Any number of hands, of any length.
play_lane:
  mov card_at, first_at
  mov any_alive, #0
  cmp rank, #1
  csel splits_left, pending, wzr, ne
  lsl splits_left, splits_left, #1
finish_hand:
  ldrb card, [card_at], #1
  ldrb state, [opening, card_x]
  cmp card, rank
  ccmp splits_left, #0, #4, eq
  b.ne split_again
  draw_one state
  draw_one state
  draw_one state
  tbz state, #7, draw_more
hand_finished:
  orr any_alive, any_alive, state
  cbz pending, last_hand
  sub pending, pending, #1
  stp lane, x7, [extras_end], #16
  b finish_hand
draw_more:
  draw_one state
  tbz state, #7, draw_more
  b hand_finished
split_again:
  sub splits_left, splits_left, #1
  add pending, pending, #1
  b finish_hand

check_shoe:
  add x13, shoes, w27, uxtw
  ldrb w13, [x13, #(SHOE_UNFINISHED - DECK_CARDS)]
  cbz w13, shoe_ready
  call_finish_shuffle
  ldrb rank, [lane, seat_offset]
  ldrb other, [lane, #SPLITTING]
  and rank, rank, other
  and pending, other, #1
  mov extras_end, extras_start
  b play_lane

.p2align 6
finish_dealer:
  address states, lane_numbers
  ldr q_k_lanes, [states]
  address states, _next_states
  mov half, x0
dealer_lane:
  next_lane_to_finish
  sub other, end, #(DECK_CARDS - READY_CARDS)
  cmp temp, other
  b.hi dealer_past_ready
dealer_again:
  mov card_at, first_at
  mov opening, x7
  draw_one state
  draw_one state
  draw_one state
  tbz state, #7, dealer_more
dealer_finished:
  sub temp_x, card_at, shoes
  sub other, end, #(DECK_CARDS - READY_CARDS)
  cmp temp, other
  b.hi dealer_check
dealer_ready:
  strh temp, [lane_words, #POS]
  ands state, state, #31
  csinc state, state, wzr, ne
  lsl state, state, #1
  add state, state, #HARD_SCORE
  strb state, [lane, #DEALER_VALUE]
  count_cards
  cbnz to_finish, dealer_lane
  ret

dealer_more:
  draw_one state
  tbz state, #7, dealer_more
  b dealer_finished

// The dealer drew past the shuffled cards, which are followed by zeros. Go
// back to the first zero.
dealer_past_ready:
  add x13, shoes, w27, uxtw
  ldrb w13, [x13, #(SHOE_UNFINISHED - DECK_CARDS)]
  cbz w13, dealer_again
  add first_at, shoes, w15, uxtw
  call_finish_shuffle
  b dealer_again

dealer_check:
  add x13, shoes, w27, uxtw
  ldrb w13, [x13, #(SHOE_UNFINISHED - DECK_CARDS)]
  cbz w13, dealer_ready
  mov x7, opening
  call_finish_shuffle
  b dealer_again
