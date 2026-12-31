// Reads the arguments, keeps every table supplied with shoes, stops on exactly
// the right round, and prints the results.

.include "layout.inc"

.set CLOCK_MONOTONIC, 6

// The most rounds that the shoes in play can still give.
.set MOST_ROUNDS, LANES * MAX_ROUNDS_PER_SHOE

// Stack space used by simulate.
.set WAITING, 0             // two masks of tables waiting for a new shoe
.set EMPTY_SHOES, 16        // the two masks from _play_round
.set SAVED_EARNINGS, 32
.set FRAME, 80

rounds .req x19
played .req x20
next_progress .req x21
interval .req x22
seed .req w23
waiting_count .req x24
batch_rounds .req x25
started .req x27
earnings .req x28

// Until the arguments have been read.
argc .req w20
argc_x .req x20
argv .req x21

.text
.globl _main
.p2align 4
_main:
  save_registers
  sub sp, sp, #FRAME
  mov argc_x, x0
  mov argv, x1

  cmp argc, #3
  b.gt usage
  mov w19, #(1000000 & 0xffff)
  movk w19, #(1000000 >> 16), lsl #16
  cmp argc, #2
  b.lt read_seed
  ldr x0, [argv, #8]
  mov x1, #0x7fffffff
  bl parse_number
  cbz x0, usage
  mov rounds, x0
read_seed:
  cmp argc, #3
  b.lt seed_from_time
  ldr x0, [argv, #16]
  mov x1, #0xffffffff
  bl parse_number
  b run
seed_from_time:
  mov x0, #0
  bl _time

run:
  mov seed, w0
  address earnings, _earnings
  mov w0, #CLOCK_MONOTONIC
  bl _clock_gettime_nsec_np
  mov started, x0
  mov w0, seed
  bl _prepare_shuffle
  bl simulate
  bl print_results

  mov w0, #0
  add sp, sp, #FRAME
  restore_registers
  ret

parse_number:
  mov x2, x0
  mov x0, #0
  mov x5, #10
  ldrb w3, [x2]
  cbz w3, usage
1:
  sub w3, w3, #48
  cmp w3, #9
  b.hi usage
  madd x0, x0, x5, x3
  cmp x0, x1
  b.hi usage
  ldrb w3, [x2, #1]!
  cbnz w3, 1b
  ret

usage:
  mov w0, #2
  address x1, usage_text
  mov x2, #36
  bl _write
  mov w0, #1
  bl _exit

// ---------------------------------------------------------------- Simulating

lane .req x10
in_group .req x12
lane_at .req x13
last_deal .req w11

// Takes the first table out of the masks in x0 and x1 and puts its number in
// byte \at of w8.
.macro next_waiting at
  cmp x0, #0
  csel x9, x0, x1, ne
  rbit x10, x9
  clz x10, x10
  add w11, w10, #64
  csel w10, w10, w11, ne
  sub x12, x9, #1
  and x9, x9, x12
  csel x1, x1, x9, ne
  csel x0, x9, x0, ne
  orr w8, w8, w10, lsl #(8 * \at)
.endm

simulate:
  stp x29, x30, [sp, #-16]!
  mov x29, sp
  mov played, #0
  mov interval, #0
  cmp rounds, #1000
  b.le 1f
  mov x9, #100
  udiv interval, rounds, x9
1:
  mov next_progress, interval

  // Each table always uses the same part of memory for its shoes, so its
  // LAST_DEAL never changes.
  address x9, _groups
  mov lane, #0
  mov last_deal, #(DECK_CARDS - CUT_CARDS)
set_last_deal:
  and in_group, lane, #15
  lsr lane_at, lane, #4
  add lane_at, x9, lane_at, lsl #GROUP_SHIFT
  add lane_at, lane_at, in_group, lsl #1
  strh last_deal, [lane_at, #LAST_DEAL]
  add w14, last_deal, #CUT_CARDS
  strh w14, [lane_at, #END]
  add last_deal, last_deal, #SHOE_SIZE
  add lane, lane, #1
  cmp lane, #LANES
  b.ne set_last_deal

  mov x9, #(2 * MOST_ROUNDS)
  cmp rounds, x9
  b.lt play_last_shoes
  bl fill_table
  stp xzr, xzr, [sp, #(16 + WAITING)]

// Play a round everywhere, then replace the shoes that ran out. Once the shoes
// in play could reach the total by themselves, stop replacing them and let
// them run out. That way every shoe up to this point is played to its end.
play_shoes:
  bl _play_round
  cbz w0, play_last_shoes
  add played, played, w0, uxtw
  stp x1, x2, [sp, #(16 + EMPTY_SHOES)]
  bl show_progress
  ldp x0, x1, [sp, #(16 + EMPTY_SHOES)]
  add x9, played, #MOST_ROUNDS
  cmp x9, rounds
  b.gt play_shoes

  ldp x2, x3, [sp, #(16 + WAITING)]
  orr x0, x0, x2
  orr x1, x1, x3
  fmov d0, x0
  ins v0.d[1], x1
  cnt v0.16b, v0.16b
  addv b0, v0.16b
  umov w9, v0.b[0]
  mov waiting_count, x9

  // Shoes are shuffled four at a time, so up to three tables may sit out until
  // there are four to do.
replace_shoes:
  cmp waiting_count, #4
  b.lt save_waiting
  sub waiting_count, waiting_count, #4
  mov w8, #0
  .irp at, 0, 1, 2, 3
  next_waiting \at
  .endr
  stp x0, x1, [sp, #(16 + WAITING)]
  mov w0, w8
  bl start_four_shoes
  ldp x0, x1, [sp, #(16 + WAITING)]
  b replace_shoes
save_waiting:
  stp x0, x1, [sp, #(16 + WAITING)]
  b play_shoes

// The last rounds. The other ports play one shoe after another and stop part
// way through one, so these shoes have to be cut off at the same place. Play
// 128 new shoes to the end and count their rounds. If that is too many, put the
// earnings back and play the same shoes again, with a limit on each.
play_last_shoes:
  cmp played, rounds
  b.ge simulated
  ldp x9, x10, [earnings]
  ldp x11, x12, [earnings, #16]
  ldr x13, [earnings, #32]
  stp x9, x10, [sp, #(16 + SAVED_EARNINGS)]
  stp x11, x12, [sp, #(16 + SAVED_EARNINGS + 16)]
  str x13, [sp, #(16 + SAVED_EARNINGS + 32)]
  bl fill_table
  mov batch_rounds, #0
count_batch:
  bl _play_round
  add batch_rounds, batch_rounds, w0, uxtw
  cbnz w0, count_batch
  sub x9, rounds, played
  cmp batch_rounds, x9
  b.le batch_done

  mov batch_rounds, x9
  ldp x10, x11, [sp, #(16 + SAVED_EARNINGS)]
  ldp x12, x13, [sp, #(16 + SAVED_EARNINGS + 16)]
  ldr x14, [sp, #(16 + SAVED_EARNINGS + 32)]
  stp x10, x11, [earnings]
  stp x12, x13, [earnings, #16]
  str x14, [earnings, #32]
  bl limit_rounds
replay_batch:
  bl _play_round
  cbnz w0, replay_batch
batch_done:
  add played, played, batch_rounds
  bl show_progress
  b play_last_shoes
simulated:
  ldp x29, x30, [sp], #16
  ret

.irp name, lane, in_group, lane_at, last_deal
  .unreq \name
.endr
rounds_wanted .req x9
lane .req x11
offset .req w12
in_group .req x13
lane_words .req x14
lane_bytes .req x15
limit .req x16
limit_w .req w16
is_live .req w17

// Shares out the x9 rounds still wanted, in shoe order, and rewinds every shoe
// to its first card. A shoe gets at most the rounds it has just played, which
// is how far ROUNDS_LEFT has gone down from 255.
limit_rounds:
  address x10, _groups
  mov lane, #0
  mov offset, #0
limit_lane:
  and in_group, lane, #15
  lsr lane_words, lane, #4
  add lane_words, x10, lane_words, lsl #GROUP_SHIFT
  add lane_bytes, lane_words, in_group
  add lane_words, lane_bytes, in_group
  ldrb limit_w, [lane_bytes, #ROUNDS_LEFT]
  eor limit_w, limit_w, #0xff
  cmp limit, rounds_wanted
  csel limit, limit, rounds_wanted, lo
  sub rounds_wanted, rounds_wanted, limit
  cmp limit, #0
  csetm is_live, ne
  strb limit_w, [lane_bytes, #ROUNDS_LEFT]
  strb is_live, [lane_bytes, #LIVE]
  strb wzr, [lane_bytes, #COUNT]
  strh offset, [lane_words, #POS]
  add offset, offset, #SHOE_SIZE
  add lane, lane, #1
  cmp lane, #LANES
  b.ne limit_lane
  ret

// ---------------------------------------------------------------- Shoes

// Gives every table a new shoe, in order. w0 is four table numbers, one byte
// each: 0, 1, 2, 3, and then 4 more each time.
fill_table:
  stp x29, x30, [sp, #-32]!
  mov x29, sp
  mov w0, #0x0100
  movk w0, #0x0302, lsl #16
  mov w1, #(LANES / 4)
fill_four:
  stp w0, w1, [sp, #16]
  bl start_four_shoes
  ldp w0, w1, [sp, #16]
  mov w2, #0x0404
  movk w2, #0x0404, lsl #16
  add w0, w0, w2
  subs w1, w1, #1
  b.ne fill_four
  ldp x29, x30, [sp], #32
  ret

all_groups .req x5
all_shoes .req x6
shoe_size .req w7
tables .req w8
table .req w9
column .req w10
column_x .req x10
group_number .req w11
group .req x11
table_bytes .req x12
table_words .req x13
shoe_offset .req w14
shoe_offset_x .req x14
yes .req w15

// Resets one table for a new shoe, and returns the address for the cards.
.macro start_shoe shoe, at
  ubfx table, tables, #(8 * \at), #8
  and column, table, #15
  lsr group_number, table, #4
  add group, all_groups, group, lsl #GROUP_SHIFT
  add table_bytes, group, column_x
  add table_words, table_bytes, column_x
  mul shoe_offset, table, shoe_size
  strh shoe_offset, [table_words, #POS]
  strb wzr, [table_bytes, #COUNT]
  strb yes, [table_bytes, #LIVE]
  strb yes, [table_bytes, #ROUNDS_LEFT]
  add \shoe, all_shoes, shoe_offset_x
.endm

// Shuffles the next four shoes for the four tables in w0. The other ports use
// 415 random numbers per shoe, so four shoes move the seed on by 4 * 415 steps.
start_four_shoes:
  mov tables, w0
  address all_groups, _groups
  address all_shoes, _shoes
  mov shoe_size, #SHOE_SIZE
  mov yes, #0xff
  start_shoe x0, 0
  start_shoe x1, 1
  start_shoe x2, 2
  start_shoe x3, 3
  mov w4, seed
  mov w9, #((4 * 415 * STEP) & 0xffff)
  movk w9, #(((4 * 415 * STEP) >> 16) & 0xffff), lsl #16
  add seed, seed, w9
  b _shuffle_four

// ---------------------------------------------------------------- Printing

// Prints every 1% that has been reached since the last call, on stderr.
show_progress:
  cbz interval, no_progress
  cmp next_progress, played
  b.gt no_progress
  stp x29, x30, [sp, #-32]!
  mov x29, sp
print_percent:
  mov x9, #100
  mul x9, next_progress, x9
  sdiv x9, x9, rounds
  str x9, [sp, #-16]!
  adrp x8, ___stderrp@GOTPAGE
  ldr x8, [x8, ___stderrp@GOTPAGEOFF]
  ldr x0, [x8]
  address x1, progress_format
  bl _fprintf
  add sp, sp, #16
  add next_progress, next_progress, interval
  cmp next_progress, played
  b.le print_percent
  ldp x29, x30, [sp], #32
no_progress:
  ret

seat .req x24
casino .req x25
seat_earnings .req x9
total_bets .req d8
hundred .req d9

// Earnings are kept in units of BET_UNIT. A seat's return is its earnings as a
// percentage of a bet of 10 every round.
print_results:
  stp x29, x30, [sp, #-48]!
  mov x29, sp
  stp d8, d9, [sp, #16]
  stp x24, x25, [sp, #32]
  sub sp, sp, #32
  mov seat, #0
  mov casino, #0
  scvtf total_bets, rounds
  fmov d9, #10.0
  fmul total_bets, total_bets, d9
  mov x9, #100
  scvtf hundred, x9
print_seat:
  ldr seat_earnings, [earnings, seat, lsl #3]
  mov x10, #BET_UNIT
  mul seat_earnings, seat_earnings, x10
  sub casino, casino, seat_earnings
  scvtf d0, seat_earnings
  fdiv d0, d0, total_bets
  fmul d0, d0, hundred
  add seat, seat, #1
  stp seat, seat_earnings, [sp]
  str d0, [sp, #16]
  address x0, player_format
  bl _printf
  cmp seat, #SEATS
  b.ne print_seat

  str casino, [sp]
  address x0, casino_format
  bl _printf

  mov w0, #CLOCK_MONOTONIC
  bl _clock_gettime_nsec_np
  sub x0, x0, started
  ucvtf d0, x0
  mov x9, #(1000000000 & 0xffff)
  movk x9, #(1000000000 >> 16), lsl #16
  scvtf d1, x9
  fdiv d0, d0, d1
  str rounds, [sp]
  str d0, [sp, #8]
  address x0, played_format
  bl _printf

  add sp, sp, #32
  ldp d8, d9, [sp, #16]
  ldp x24, x25, [sp, #32]
  ldp x29, x30, [sp], #48
  ret

.section __TEXT,__cstring,cstring_literals
usage_text:
  .ascii "Usage: AsmBlackJack [rounds [seed]]\n\0"
progress_format:
  .asciz "\tProgress: %d%%\r"
player_format:
  .asciz "Player %d earnings: %lld\t\tReturn: %.2f%%\n"
casino_format:
  .asciz "Casino earnings: %lld\n"
played_format:
  .asciz "Played %d rounds in %.3f seconds\n"
