// Shuffles four shoes at once. Swap targets are computed 32 at a time, three
// batches ahead of the swaps that use them. The last three batches have no swaps
// of their own left to prepare for, so they compute the first targets of the next
// four shoes instead. The instructions are interleaved to keep every execution
// unit busy. bfi can only run once per cycle on an M4, so half of the dealt cards
// are packed with orr instead.
.include "layout.inc"
.text
.globl _shuffle_four
.p2align 6
_shuffle_four:
stp x29,x30,[sp,#-160]!
stp x19,x20,[sp,#16]
stp x21,x22,[sp,#32]
stp x23,x24,[sp,#48]
stp x25,x26,[sp,#64]
stp x27,x28,[sp,#80]
stp d8,d9,[sp,#96]
stp d10,d11,[sp,#112]
stp d12,d13,[sp,#128]
stp d14,d15,[sp,#144]
adrp x8,consts@PAGE
add x8,x8,consts@PAGEOFF
ldp q16,q0,[x8]
ldp q1,q2,[x8,#32]
ldp q3,q4,[x8,#64]
ldp q5,q6,[x8,#96]
ldp q7,q20,[x8,#128]
ldp q21,q22,[x8,#160]
mov w9,#((415*STEP)&0xffff)
movk w9,#(((415*STEP)>>16)&0xffff),lsl #16
mov w10,#1
dup v17.4s,w4
add v8.4s,v16.4s,v17.4s
str w4,[x0,#416]
strb w10,[x0,#420]
add w4,w4,w9
dup v17.4s,w4
add v9.4s,v16.4s,v17.4s
str w4,[x1,#416]
strb w10,[x1,#420]
add w4,w4,w9
dup v17.4s,w4
add v10.4s,v16.4s,v17.4s
str w4,[x2,#416]
strb w10,[x2,#420]
add w4,w4,w9
dup v17.4s,w4
add v11.4s,v16.4s,v17.4s
str w4,[x3,#416]
strb w10,[x3,#420]
add w4,w4,w9
adrp x4,decks@PAGE
add x4,x4,decks@PAGEOFF
add x15,x4,#448
add x16,x15,#448
add x17,x16,#448
adrp x8,fresh@PAGE
add x8,x8,fresh@PAGEOFF
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#0]
stp q24,q25,[x15,#0]
stp q24,q25,[x16,#0]
stp q24,q25,[x17,#0]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#32]
stp q24,q25,[x15,#32]
stp q24,q25,[x16,#32]
stp q24,q25,[x17,#32]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#64]
stp q24,q25,[x15,#64]
stp q24,q25,[x16,#64]
stp q24,q25,[x17,#64]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#96]
stp q24,q25,[x15,#96]
stp q24,q25,[x16,#96]
stp q24,q25,[x17,#96]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#128]
stp q24,q25,[x15,#128]
stp q24,q25,[x16,#128]
stp q24,q25,[x17,#128]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#160]
stp q24,q25,[x15,#160]
stp q24,q25,[x16,#160]
stp q24,q25,[x17,#160]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#192]
stp q24,q25,[x15,#192]
stp q24,q25,[x16,#192]
stp q24,q25,[x17,#192]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#224]
stp q24,q25,[x15,#224]
stp q24,q25,[x16,#224]
stp q24,q25,[x17,#224]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#256]
stp q24,q25,[x15,#256]
stp q24,q25,[x16,#256]
stp q24,q25,[x17,#256]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#288]
stp q24,q25,[x15,#288]
stp q24,q25,[x16,#288]
stp q24,q25,[x17,#288]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#320]
stp q24,q25,[x15,#320]
stp q24,q25,[x16,#320]
stp q24,q25,[x17,#320]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#352]
stp q24,q25,[x15,#352]
stp q24,q25,[x16,#352]
stp q24,q25,[x17,#352]
ldp q24,q25,[x8],#32
stp q24,q25,[x4,#384]
stp q24,q25,[x15,#384]
stp q24,q25,[x16,#384]
stp q24,q25,[x17,#384]
add x5,x4,#415
adrp x6,targets@PAGE
add x6,x6,targets@PAGEOFF
mov x27,x6
mov w7,#46
.p2align 6
1:
ldp x11,x23,[x6,#0]
add v25.4s,v8.4s,v0.4s
ldp x12,x24,[x6,#16]
ushr v26.4s,v8.4s,#16
ldp x13,x25,[x6,#32]
ldp x14,x26,[x6,#48]
eor v24.16b,v8.16b,v26.16b
and x8,x11,#0xffff
ldrb w9,[x5,#0]
ushr v27.4s,v25.4s,#16
ldrb w19,[x4,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x4,x8]
and x8,x12,#0xffff
add v8.4s,v8.4s,v1.4s
ldrb w9,[x5,#448]
ldrb w20,[x15,x8]
mul v24.4s,v24.4s,v2.4s
strb w9,[x15,x8]
and x8,x13,#0xffff
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#896]
ushr v26.4s,v24.4s,#15
ldrb w21,[x16,x8]
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
and x8,x14,#0xffff
ldrb w9,[x5,#1344]
eor v24.16b,v24.16b,v26.16b
ldrb w22,[x17,x8]
strb w9,[x17,x8]
eor v25.16b,v25.16b,v27.16b
ubfx x8,x11,#16,#16
mul v24.4s,v24.4s,v3.4s
ldurb w9,[x5,#-1]
ldrb w10,[x4,x8]
mul v25.4s,v25.4s,v3.4s
strb w9,[x4,x8]
bfi x19,x10,#8,#8
ushr v26.4s,v24.4s,#15
ubfx x8,x12,#16,#16
ldrb w9,[x5,#447]
ushr v27.4s,v25.4s,#15
ldrb w10,[x15,x8]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#8,#8
eor3 v25.16b,v25.16b,v27.16b,v7.16b
ubfx x8,x13,#16,#16
ldrb w9,[x5,#895]
sqdmulh v24.4s,v24.4s,v4.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
sqdmulh v25.4s,v25.4s,v5.4s
bfi x21,x10,#8,#8
addhn v28.4h,v24.4s,v4.4s
ubfx x8,x14,#16,#16
ldrb w9,[x5,#1343]
addhn2 v28.8h,v25.4s,v5.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
add v25.4s,v9.4s,v0.4s
bfi x22,x10,#8,#8
ubfx x8,x11,#32,#16
ushr v26.4s,v9.4s,#16
ldurb w9,[x5,#-2]
eor v24.16b,v9.16b,v26.16b
ldrb w10,[x4,x8]
strb w9,[x4,x8]
ushr v27.4s,v25.4s,#16
orr x19,x19,x10,lsl #16
ubfx x8,x12,#32,#16
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#446]
add v9.4s,v9.4s,v1.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v24.4s,v24.4s,v2.4s
orr x20,x20,x10,lsl #16
ubfx x8,x13,#32,#16
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#894]
ldrb w10,[x16,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
orr x21,x21,x10,lsl #16
ubfx x8,x14,#32,#16
eor v24.16b,v24.16b,v26.16b
ldrb w9,[x5,#1342]
ldrb w10,[x17,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x17,x8]
orr x22,x22,x10,lsl #16
mul v24.4s,v24.4s,v3.4s
lsr x8,x11,#48
mul v25.4s,v25.4s,v3.4s
ldurb w9,[x5,#-3]
ldrb w10,[x4,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#24,#8
ushr v27.4s,v25.4s,#15
lsr x8,x12,#48
ldrb w9,[x5,#445]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
ldrb w10,[x15,x8]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#24,#8
sqdmulh v24.4s,v24.4s,v4.4s
lsr x8,x13,#48
ldrb w9,[x5,#893]
sqdmulh v25.4s,v25.4s,v5.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn v29.4h,v24.4s,v4.4s
bfi x21,x10,#24,#8
addhn2 v29.8h,v25.4s,v5.4s
lsr x8,x14,#48
ldrb w9,[x5,#1341]
stp q28,q29,[x6,#192]
ldrb w10,[x17,x8]
strb w9,[x17,x8]
add v25.4s,v10.4s,v0.4s
bfi x22,x10,#24,#8
and x8,x23,#0xffff
ushr v26.4s,v10.4s,#16
ldurb w9,[x5,#-4]
eor v24.16b,v10.16b,v26.16b
ldrb w10,[x4,x8]
strb w9,[x4,x8]
ushr v27.4s,v25.4s,#16
orr x19,x19,x10,lsl #32
and x8,x24,#0xffff
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#444]
add v10.4s,v10.4s,v1.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v24.4s,v24.4s,v2.4s
orr x20,x20,x10,lsl #32
and x8,x25,#0xffff
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#892]
ldrb w10,[x16,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
orr x21,x21,x10,lsl #32
and x8,x26,#0xffff
eor v24.16b,v24.16b,v26.16b
ldrb w9,[x5,#1340]
ldrb w10,[x17,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x17,x8]
orr x22,x22,x10,lsl #32
mul v24.4s,v24.4s,v3.4s
ubfx x8,x23,#16,#16
mul v25.4s,v25.4s,v3.4s
ldurb w9,[x5,#-5]
ldrb w10,[x4,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#40,#8
ushr v27.4s,v25.4s,#15
ubfx x8,x24,#16,#16
ldrb w9,[x5,#443]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
ldrb w10,[x15,x8]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#40,#8
sqdmulh v24.4s,v24.4s,v4.4s
ubfx x8,x25,#16,#16
ldrb w9,[x5,#891]
sqdmulh v25.4s,v25.4s,v5.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn v30.4h,v24.4s,v4.4s
bfi x21,x10,#40,#8
addhn2 v30.8h,v25.4s,v5.4s
ubfx x8,x26,#16,#16
ldrb w9,[x5,#1339]
add v25.4s,v11.4s,v0.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
ushr v26.4s,v11.4s,#16
bfi x22,x10,#40,#8
ubfx x8,x23,#32,#16
eor v24.16b,v11.16b,v26.16b
ldurb w9,[x5,#-6]
ushr v27.4s,v25.4s,#16
ldrb w10,[x4,x8]
strb w9,[x4,x8]
eor v25.16b,v25.16b,v27.16b
orr x19,x19,x10,lsl #48
ubfx x8,x24,#32,#16
add v11.4s,v11.4s,v1.4s
ldrb w9,[x5,#442]
mul v24.4s,v24.4s,v2.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v25.4s,v25.4s,v2.4s
orr x20,x20,x10,lsl #48
ubfx x8,x25,#32,#16
ushr v26.4s,v24.4s,#15
ldrb w9,[x5,#890]
ldrb w10,[x16,x8]
ushr v27.4s,v25.4s,#15
strb w9,[x16,x8]
eor v24.16b,v24.16b,v26.16b
orr x21,x21,x10,lsl #48
ubfx x8,x26,#32,#16
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#1338]
ldrb w10,[x17,x8]
mul v24.4s,v24.4s,v3.4s
strb w9,[x17,x8]
orr x22,x22,x10,lsl #48
mul v25.4s,v25.4s,v3.4s
lsr x8,x23,#48
ushr v26.4s,v24.4s,#15
ldurb w9,[x5,#-7]
ldrb w10,[x4,x8]
ushr v27.4s,v25.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#56,#8
eor3 v24.16b,v24.16b,v26.16b,v7.16b
lsr x8,x24,#48
ldrb w9,[x5,#441]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
ldrb w10,[x15,x8]
sqdmulh v24.4s,v24.4s,v4.4s
strb w9,[x15,x8]
bfi x20,x10,#56,#8
sqdmulh v25.4s,v25.4s,v5.4s
lsr x8,x25,#48
ldrb w9,[x5,#889]
addhn v31.4h,v24.4s,v4.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn2 v31.8h,v25.4s,v5.4s
bfi x21,x10,#56,#8
stp q30,q31,[x6,#224]
lsr x8,x26,#48
ldrb w9,[x5,#1337]
sub v4.4s,v4.4s,v6.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
sub v5.4s,v5.4s,v6.4s
bfi x22,x10,#56,#8
str x19,[x0],#8
str x20,[x1],#8
str x21,[x2],#8
str x22,[x3],#8
sub x5,x5,#8
add x6,x6,#64
subs w7,w7,#1
b.ne 1b
mov w9,#((1268*STEP)&0xffff)
movk w9,#(((1268*STEP)>>16)&0xffff),lsl #16
dup v17.4s,w9
adrp x8,consts@PAGE
add x8,x8,consts@PAGEOFF
add v8.4s,v8.4s,v17.4s
add v9.4s,v9.4s,v17.4s
add v10.4s,v10.4s,v17.4s
add v11.4s,v11.4s,v17.4s
ldp q4,q5,[x8,#192]
ldp x11,x23,[x6,#0]
add v25.4s,v8.4s,v0.4s
ldp x12,x24,[x6,#16]
ushr v26.4s,v8.4s,#16
ldp x13,x25,[x6,#32]
ldp x14,x26,[x6,#48]
eor v24.16b,v8.16b,v26.16b
and x8,x11,#0xffff
ldrb w9,[x5,#0]
ushr v27.4s,v25.4s,#16
ldrb w19,[x4,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x4,x8]
and x8,x12,#0xffff
add v8.4s,v8.4s,v1.4s
ldrb w9,[x5,#448]
ldrb w20,[x15,x8]
mul v24.4s,v24.4s,v2.4s
strb w9,[x15,x8]
and x8,x13,#0xffff
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#896]
ushr v26.4s,v24.4s,#15
ldrb w21,[x16,x8]
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
and x8,x14,#0xffff
ldrb w9,[x5,#1344]
eor v24.16b,v24.16b,v26.16b
ldrb w22,[x17,x8]
strb w9,[x17,x8]
eor v25.16b,v25.16b,v27.16b
ubfx x8,x11,#16,#16
mul v24.4s,v24.4s,v3.4s
ldurb w9,[x5,#-1]
ldrb w10,[x4,x8]
mul v25.4s,v25.4s,v3.4s
strb w9,[x4,x8]
bfi x19,x10,#8,#8
ushr v26.4s,v24.4s,#15
ubfx x8,x12,#16,#16
ldrb w9,[x5,#447]
ushr v27.4s,v25.4s,#15
ldrb w10,[x15,x8]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#8,#8
eor3 v25.16b,v25.16b,v27.16b,v7.16b
ubfx x8,x13,#16,#16
ldrb w9,[x5,#895]
sqdmulh v24.4s,v24.4s,v4.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
sqdmulh v25.4s,v25.4s,v5.4s
bfi x21,x10,#8,#8
addhn v28.4h,v24.4s,v4.4s
ubfx x8,x14,#16,#16
ldrb w9,[x5,#1343]
addhn2 v28.8h,v25.4s,v5.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
add v25.4s,v9.4s,v0.4s
bfi x22,x10,#8,#8
ubfx x8,x11,#32,#16
ushr v26.4s,v9.4s,#16
ldurb w9,[x5,#-2]
eor v24.16b,v9.16b,v26.16b
ldrb w10,[x4,x8]
strb w9,[x4,x8]
ushr v27.4s,v25.4s,#16
orr x19,x19,x10,lsl #16
ubfx x8,x12,#32,#16
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#446]
add v9.4s,v9.4s,v1.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v24.4s,v24.4s,v2.4s
orr x20,x20,x10,lsl #16
ubfx x8,x13,#32,#16
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#894]
ldrb w10,[x16,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
orr x21,x21,x10,lsl #16
ubfx x8,x14,#32,#16
eor v24.16b,v24.16b,v26.16b
ldrb w9,[x5,#1342]
ldrb w10,[x17,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x17,x8]
orr x22,x22,x10,lsl #16
mul v24.4s,v24.4s,v3.4s
lsr x8,x11,#48
mul v25.4s,v25.4s,v3.4s
ldurb w9,[x5,#-3]
ldrb w10,[x4,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#24,#8
ushr v27.4s,v25.4s,#15
lsr x8,x12,#48
ldrb w9,[x5,#445]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
ldrb w10,[x15,x8]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#24,#8
sqdmulh v24.4s,v24.4s,v4.4s
lsr x8,x13,#48
ldrb w9,[x5,#893]
sqdmulh v25.4s,v25.4s,v5.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn v29.4h,v24.4s,v4.4s
bfi x21,x10,#24,#8
addhn2 v29.8h,v25.4s,v5.4s
lsr x8,x14,#48
ldrb w9,[x5,#1341]
stp q28,q29,[x27,#0]
ldrb w10,[x17,x8]
strb w9,[x17,x8]
add v25.4s,v10.4s,v0.4s
bfi x22,x10,#24,#8
and x8,x23,#0xffff
ushr v26.4s,v10.4s,#16
ldurb w9,[x5,#-4]
eor v24.16b,v10.16b,v26.16b
ldrb w10,[x4,x8]
strb w9,[x4,x8]
ushr v27.4s,v25.4s,#16
orr x19,x19,x10,lsl #32
and x8,x24,#0xffff
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#444]
add v10.4s,v10.4s,v1.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v24.4s,v24.4s,v2.4s
orr x20,x20,x10,lsl #32
and x8,x25,#0xffff
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#892]
ldrb w10,[x16,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
orr x21,x21,x10,lsl #32
and x8,x26,#0xffff
eor v24.16b,v24.16b,v26.16b
ldrb w9,[x5,#1340]
ldrb w10,[x17,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x17,x8]
orr x22,x22,x10,lsl #32
mul v24.4s,v24.4s,v3.4s
ubfx x8,x23,#16,#16
mul v25.4s,v25.4s,v3.4s
ldurb w9,[x5,#-5]
ldrb w10,[x4,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#40,#8
ushr v27.4s,v25.4s,#15
ubfx x8,x24,#16,#16
ldrb w9,[x5,#443]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
ldrb w10,[x15,x8]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#40,#8
sqdmulh v24.4s,v24.4s,v4.4s
ubfx x8,x25,#16,#16
ldrb w9,[x5,#891]
sqdmulh v25.4s,v25.4s,v5.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn v30.4h,v24.4s,v4.4s
bfi x21,x10,#40,#8
addhn2 v30.8h,v25.4s,v5.4s
ubfx x8,x26,#16,#16
ldrb w9,[x5,#1339]
add v25.4s,v11.4s,v0.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
ushr v26.4s,v11.4s,#16
bfi x22,x10,#40,#8
ubfx x8,x23,#32,#16
eor v24.16b,v11.16b,v26.16b
ldurb w9,[x5,#-6]
ushr v27.4s,v25.4s,#16
ldrb w10,[x4,x8]
strb w9,[x4,x8]
eor v25.16b,v25.16b,v27.16b
orr x19,x19,x10,lsl #48
ubfx x8,x24,#32,#16
add v11.4s,v11.4s,v1.4s
ldrb w9,[x5,#442]
mul v24.4s,v24.4s,v2.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v25.4s,v25.4s,v2.4s
orr x20,x20,x10,lsl #48
ubfx x8,x25,#32,#16
ushr v26.4s,v24.4s,#15
ldrb w9,[x5,#890]
ldrb w10,[x16,x8]
ushr v27.4s,v25.4s,#15
strb w9,[x16,x8]
eor v24.16b,v24.16b,v26.16b
orr x21,x21,x10,lsl #48
ubfx x8,x26,#32,#16
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#1338]
ldrb w10,[x17,x8]
mul v24.4s,v24.4s,v3.4s
strb w9,[x17,x8]
orr x22,x22,x10,lsl #48
mul v25.4s,v25.4s,v3.4s
lsr x8,x23,#48
ushr v26.4s,v24.4s,#15
ldurb w9,[x5,#-7]
ldrb w10,[x4,x8]
ushr v27.4s,v25.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#56,#8
eor3 v24.16b,v24.16b,v26.16b,v7.16b
lsr x8,x24,#48
ldrb w9,[x5,#441]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
ldrb w10,[x15,x8]
sqdmulh v24.4s,v24.4s,v4.4s
strb w9,[x15,x8]
bfi x20,x10,#56,#8
sqdmulh v25.4s,v25.4s,v5.4s
lsr x8,x25,#48
ldrb w9,[x5,#889]
addhn v31.4h,v24.4s,v4.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn2 v31.8h,v25.4s,v5.4s
bfi x21,x10,#56,#8
stp q30,q31,[x27,#32]
lsr x8,x26,#48
ldrb w9,[x5,#1337]
sub v4.4s,v4.4s,v6.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
sub v5.4s,v5.4s,v6.4s
bfi x22,x10,#56,#8
str x19,[x0],#8
str x20,[x1],#8
str x21,[x2],#8
str x22,[x3],#8
sub x5,x5,#8
add x6,x6,#64
ldp x11,x23,[x6,#0]
add v25.4s,v8.4s,v0.4s
ldp x12,x24,[x6,#16]
ushr v26.4s,v8.4s,#16
ldp x13,x25,[x6,#32]
ldp x14,x26,[x6,#48]
eor v24.16b,v8.16b,v26.16b
and x8,x11,#0xffff
ldrb w9,[x5,#0]
ushr v27.4s,v25.4s,#16
ldrb w19,[x4,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x4,x8]
and x8,x12,#0xffff
add v8.4s,v8.4s,v1.4s
ldrb w9,[x5,#448]
ldrb w20,[x15,x8]
mul v24.4s,v24.4s,v2.4s
strb w9,[x15,x8]
and x8,x13,#0xffff
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#896]
ushr v26.4s,v24.4s,#15
ldrb w21,[x16,x8]
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
and x8,x14,#0xffff
ldrb w9,[x5,#1344]
eor v24.16b,v24.16b,v26.16b
ldrb w22,[x17,x8]
strb w9,[x17,x8]
eor v25.16b,v25.16b,v27.16b
ubfx x8,x11,#16,#16
mul v24.4s,v24.4s,v3.4s
ldurb w9,[x5,#-1]
ldrb w10,[x4,x8]
mul v25.4s,v25.4s,v3.4s
strb w9,[x4,x8]
bfi x19,x10,#8,#8
ushr v26.4s,v24.4s,#15
ubfx x8,x12,#16,#16
ldrb w9,[x5,#447]
ushr v27.4s,v25.4s,#15
ldrb w10,[x15,x8]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#8,#8
eor3 v25.16b,v25.16b,v27.16b,v7.16b
ubfx x8,x13,#16,#16
ldrb w9,[x5,#895]
sqdmulh v24.4s,v24.4s,v4.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
sqdmulh v25.4s,v25.4s,v5.4s
bfi x21,x10,#8,#8
addhn v28.4h,v24.4s,v4.4s
ubfx x8,x14,#16,#16
ldrb w9,[x5,#1343]
addhn2 v28.8h,v25.4s,v5.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
add v25.4s,v9.4s,v0.4s
bfi x22,x10,#8,#8
ubfx x8,x11,#32,#16
ushr v26.4s,v9.4s,#16
ldurb w9,[x5,#-2]
eor v24.16b,v9.16b,v26.16b
ldrb w10,[x4,x8]
strb w9,[x4,x8]
ushr v27.4s,v25.4s,#16
orr x19,x19,x10,lsl #16
ubfx x8,x12,#32,#16
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#446]
add v9.4s,v9.4s,v1.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v24.4s,v24.4s,v2.4s
orr x20,x20,x10,lsl #16
ubfx x8,x13,#32,#16
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#894]
ldrb w10,[x16,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
orr x21,x21,x10,lsl #16
ubfx x8,x14,#32,#16
eor v24.16b,v24.16b,v26.16b
ldrb w9,[x5,#1342]
ldrb w10,[x17,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x17,x8]
orr x22,x22,x10,lsl #16
mul v24.4s,v24.4s,v3.4s
lsr x8,x11,#48
mul v25.4s,v25.4s,v3.4s
ldurb w9,[x5,#-3]
ldrb w10,[x4,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#24,#8
ushr v27.4s,v25.4s,#15
lsr x8,x12,#48
ldrb w9,[x5,#445]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
ldrb w10,[x15,x8]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#24,#8
sqdmulh v24.4s,v24.4s,v4.4s
lsr x8,x13,#48
ldrb w9,[x5,#893]
sqdmulh v25.4s,v25.4s,v5.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn v29.4h,v24.4s,v4.4s
bfi x21,x10,#24,#8
addhn2 v29.8h,v25.4s,v5.4s
lsr x8,x14,#48
ldrb w9,[x5,#1341]
stp q28,q29,[x27,#64]
ldrb w10,[x17,x8]
strb w9,[x17,x8]
add v25.4s,v10.4s,v0.4s
bfi x22,x10,#24,#8
and x8,x23,#0xffff
ushr v26.4s,v10.4s,#16
ldurb w9,[x5,#-4]
eor v24.16b,v10.16b,v26.16b
ldrb w10,[x4,x8]
strb w9,[x4,x8]
ushr v27.4s,v25.4s,#16
orr x19,x19,x10,lsl #32
and x8,x24,#0xffff
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#444]
add v10.4s,v10.4s,v1.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v24.4s,v24.4s,v2.4s
orr x20,x20,x10,lsl #32
and x8,x25,#0xffff
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#892]
ldrb w10,[x16,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
orr x21,x21,x10,lsl #32
and x8,x26,#0xffff
eor v24.16b,v24.16b,v26.16b
ldrb w9,[x5,#1340]
ldrb w10,[x17,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x17,x8]
orr x22,x22,x10,lsl #32
mul v24.4s,v24.4s,v3.4s
ubfx x8,x23,#16,#16
mul v25.4s,v25.4s,v3.4s
ldurb w9,[x5,#-5]
ldrb w10,[x4,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#40,#8
ushr v27.4s,v25.4s,#15
ubfx x8,x24,#16,#16
ldrb w9,[x5,#443]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
ldrb w10,[x15,x8]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#40,#8
sqdmulh v24.4s,v24.4s,v4.4s
ubfx x8,x25,#16,#16
ldrb w9,[x5,#891]
sqdmulh v25.4s,v25.4s,v5.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn v30.4h,v24.4s,v4.4s
bfi x21,x10,#40,#8
addhn2 v30.8h,v25.4s,v5.4s
ubfx x8,x26,#16,#16
ldrb w9,[x5,#1339]
add v25.4s,v11.4s,v0.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
ushr v26.4s,v11.4s,#16
bfi x22,x10,#40,#8
ubfx x8,x23,#32,#16
eor v24.16b,v11.16b,v26.16b
ldurb w9,[x5,#-6]
ushr v27.4s,v25.4s,#16
ldrb w10,[x4,x8]
strb w9,[x4,x8]
eor v25.16b,v25.16b,v27.16b
orr x19,x19,x10,lsl #48
ubfx x8,x24,#32,#16
add v11.4s,v11.4s,v1.4s
ldrb w9,[x5,#442]
mul v24.4s,v24.4s,v2.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v25.4s,v25.4s,v2.4s
orr x20,x20,x10,lsl #48
ubfx x8,x25,#32,#16
ushr v26.4s,v24.4s,#15
ldrb w9,[x5,#890]
ldrb w10,[x16,x8]
ushr v27.4s,v25.4s,#15
strb w9,[x16,x8]
eor v24.16b,v24.16b,v26.16b
orr x21,x21,x10,lsl #48
ubfx x8,x26,#32,#16
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#1338]
ldrb w10,[x17,x8]
mul v24.4s,v24.4s,v3.4s
strb w9,[x17,x8]
orr x22,x22,x10,lsl #48
mul v25.4s,v25.4s,v3.4s
lsr x8,x23,#48
ushr v26.4s,v24.4s,#15
ldurb w9,[x5,#-7]
ldrb w10,[x4,x8]
ushr v27.4s,v25.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#56,#8
eor3 v24.16b,v24.16b,v26.16b,v7.16b
lsr x8,x24,#48
ldrb w9,[x5,#441]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
ldrb w10,[x15,x8]
sqdmulh v24.4s,v24.4s,v4.4s
strb w9,[x15,x8]
bfi x20,x10,#56,#8
sqdmulh v25.4s,v25.4s,v5.4s
lsr x8,x25,#48
ldrb w9,[x5,#889]
addhn v31.4h,v24.4s,v4.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn2 v31.8h,v25.4s,v5.4s
bfi x21,x10,#56,#8
stp q30,q31,[x27,#96]
lsr x8,x26,#48
ldrb w9,[x5,#1337]
sub v4.4s,v4.4s,v6.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
sub v5.4s,v5.4s,v6.4s
bfi x22,x10,#56,#8
str x19,[x0],#8
str x20,[x1],#8
str x21,[x2],#8
str x22,[x3],#8
sub x5,x5,#8
add x6,x6,#64
ldp x11,x23,[x6,#0]
add v25.4s,v8.4s,v0.4s
ldp x12,x24,[x6,#16]
ushr v26.4s,v8.4s,#16
ldp x13,x25,[x6,#32]
ldp x14,x26,[x6,#48]
eor v24.16b,v8.16b,v26.16b
and x8,x11,#0xffff
ldrb w9,[x5,#0]
ushr v27.4s,v25.4s,#16
ldrb w19,[x4,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x4,x8]
and x8,x12,#0xffff
add v8.4s,v8.4s,v1.4s
ldrb w9,[x5,#448]
ldrb w20,[x15,x8]
mul v24.4s,v24.4s,v2.4s
strb w9,[x15,x8]
and x8,x13,#0xffff
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#896]
ushr v26.4s,v24.4s,#15
ldrb w21,[x16,x8]
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
and x8,x14,#0xffff
ldrb w9,[x5,#1344]
eor v24.16b,v24.16b,v26.16b
ldrb w22,[x17,x8]
strb w9,[x17,x8]
eor v25.16b,v25.16b,v27.16b
ubfx x8,x11,#16,#16
mul v24.4s,v24.4s,v3.4s
ldurb w9,[x5,#-1]
ldrb w10,[x4,x8]
mul v25.4s,v25.4s,v3.4s
strb w9,[x4,x8]
bfi x19,x10,#8,#8
ushr v26.4s,v24.4s,#15
ubfx x8,x12,#16,#16
ldrb w9,[x5,#447]
ushr v27.4s,v25.4s,#15
ldrb w10,[x15,x8]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#8,#8
eor3 v25.16b,v25.16b,v27.16b,v7.16b
ubfx x8,x13,#16,#16
ldrb w9,[x5,#895]
sqdmulh v24.4s,v24.4s,v4.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
sqdmulh v25.4s,v25.4s,v5.4s
bfi x21,x10,#8,#8
addhn v28.4h,v24.4s,v4.4s
ubfx x8,x14,#16,#16
ldrb w9,[x5,#1343]
addhn2 v28.8h,v25.4s,v5.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
add v25.4s,v9.4s,v0.4s
bfi x22,x10,#8,#8
ubfx x8,x11,#32,#16
ushr v26.4s,v9.4s,#16
ldurb w9,[x5,#-2]
eor v24.16b,v9.16b,v26.16b
ldrb w10,[x4,x8]
strb w9,[x4,x8]
ushr v27.4s,v25.4s,#16
orr x19,x19,x10,lsl #16
ubfx x8,x12,#32,#16
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#446]
add v9.4s,v9.4s,v1.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v24.4s,v24.4s,v2.4s
orr x20,x20,x10,lsl #16
ubfx x8,x13,#32,#16
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#894]
ldrb w10,[x16,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
orr x21,x21,x10,lsl #16
ubfx x8,x14,#32,#16
eor v24.16b,v24.16b,v26.16b
ldrb w9,[x5,#1342]
ldrb w10,[x17,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x17,x8]
orr x22,x22,x10,lsl #16
mul v24.4s,v24.4s,v3.4s
lsr x8,x11,#48
mul v25.4s,v25.4s,v3.4s
ldurb w9,[x5,#-3]
ldrb w10,[x4,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#24,#8
ushr v27.4s,v25.4s,#15
lsr x8,x12,#48
ldrb w9,[x5,#445]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
ldrb w10,[x15,x8]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#24,#8
sqdmulh v24.4s,v24.4s,v4.4s
lsr x8,x13,#48
ldrb w9,[x5,#893]
sqdmulh v25.4s,v25.4s,v5.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn v29.4h,v24.4s,v4.4s
bfi x21,x10,#24,#8
addhn2 v29.8h,v25.4s,v5.4s
lsr x8,x14,#48
ldrb w9,[x5,#1341]
stp q28,q29,[x27,#128]
ldrb w10,[x17,x8]
strb w9,[x17,x8]
add v25.4s,v10.4s,v0.4s
bfi x22,x10,#24,#8
and x8,x23,#0xffff
ushr v26.4s,v10.4s,#16
ldurb w9,[x5,#-4]
eor v24.16b,v10.16b,v26.16b
ldrb w10,[x4,x8]
strb w9,[x4,x8]
ushr v27.4s,v25.4s,#16
orr x19,x19,x10,lsl #32
and x8,x24,#0xffff
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#444]
add v10.4s,v10.4s,v1.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v24.4s,v24.4s,v2.4s
orr x20,x20,x10,lsl #32
and x8,x25,#0xffff
mul v25.4s,v25.4s,v2.4s
ldrb w9,[x5,#892]
ldrb w10,[x16,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x16,x8]
ushr v27.4s,v25.4s,#15
orr x21,x21,x10,lsl #32
and x8,x26,#0xffff
eor v24.16b,v24.16b,v26.16b
ldrb w9,[x5,#1340]
ldrb w10,[x17,x8]
eor v25.16b,v25.16b,v27.16b
strb w9,[x17,x8]
orr x22,x22,x10,lsl #32
mul v24.4s,v24.4s,v3.4s
ubfx x8,x23,#16,#16
mul v25.4s,v25.4s,v3.4s
ldurb w9,[x5,#-5]
ldrb w10,[x4,x8]
ushr v26.4s,v24.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#40,#8
ushr v27.4s,v25.4s,#15
ubfx x8,x24,#16,#16
ldrb w9,[x5,#443]
eor3 v24.16b,v24.16b,v26.16b,v7.16b
ldrb w10,[x15,x8]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
strb w9,[x15,x8]
bfi x20,x10,#40,#8
sqdmulh v24.4s,v24.4s,v4.4s
ubfx x8,x25,#16,#16
ldrb w9,[x5,#891]
sqdmulh v25.4s,v25.4s,v5.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn v30.4h,v24.4s,v4.4s
bfi x21,x10,#40,#8
addhn2 v30.8h,v25.4s,v5.4s
ubfx x8,x26,#16,#16
ldrb w9,[x5,#1339]
add v25.4s,v11.4s,v0.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
ushr v26.4s,v11.4s,#16
bfi x22,x10,#40,#8
ubfx x8,x23,#32,#16
eor v24.16b,v11.16b,v26.16b
ldurb w9,[x5,#-6]
ushr v27.4s,v25.4s,#16
ldrb w10,[x4,x8]
strb w9,[x4,x8]
eor v25.16b,v25.16b,v27.16b
orr x19,x19,x10,lsl #48
ubfx x8,x24,#32,#16
add v11.4s,v11.4s,v1.4s
ldrb w9,[x5,#442]
mul v24.4s,v24.4s,v2.4s
ldrb w10,[x15,x8]
strb w9,[x15,x8]
mul v25.4s,v25.4s,v2.4s
orr x20,x20,x10,lsl #48
ubfx x8,x25,#32,#16
ushr v26.4s,v24.4s,#15
ldrb w9,[x5,#890]
ldrb w10,[x16,x8]
ushr v27.4s,v25.4s,#15
strb w9,[x16,x8]
eor v24.16b,v24.16b,v26.16b
orr x21,x21,x10,lsl #48
ubfx x8,x26,#32,#16
eor v25.16b,v25.16b,v27.16b
ldrb w9,[x5,#1338]
ldrb w10,[x17,x8]
mul v24.4s,v24.4s,v3.4s
strb w9,[x17,x8]
orr x22,x22,x10,lsl #48
mul v25.4s,v25.4s,v3.4s
lsr x8,x23,#48
ushr v26.4s,v24.4s,#15
ldurb w9,[x5,#-7]
ldrb w10,[x4,x8]
ushr v27.4s,v25.4s,#15
strb w9,[x4,x8]
bfi x19,x10,#56,#8
eor3 v24.16b,v24.16b,v26.16b,v7.16b
lsr x8,x24,#48
ldrb w9,[x5,#441]
eor3 v25.16b,v25.16b,v27.16b,v7.16b
ldrb w10,[x15,x8]
sqdmulh v24.4s,v24.4s,v4.4s
strb w9,[x15,x8]
bfi x20,x10,#56,#8
sqdmulh v25.4s,v25.4s,v5.4s
lsr x8,x25,#48
ldrb w9,[x5,#889]
addhn v31.4h,v24.4s,v4.4s
ldrb w10,[x16,x8]
strb w9,[x16,x8]
addhn2 v31.8h,v25.4s,v5.4s
bfi x21,x10,#56,#8
stp q30,q31,[x27,#160]
lsr x8,x26,#48
ldrb w9,[x5,#1337]
sub v4.4s,v4.4s,v6.4s
ldrb w10,[x17,x8]
strb w9,[x17,x8]
sub v5.4s,v5.4s,v6.4s
bfi x22,x10,#56,#8
str x19,[x0],#8
str x20,[x1],#8
str x21,[x2],#8
str x22,[x3],#8
sub x5,x5,#8
add x6,x6,#64
movi v18.2d,#0
ldr q16,[x4]
ldr d17,[x4,#16]
stur q16,[x0,#29]
stur d17,[x0,#45]
str q18,[x0]
str d18,[x0,#16]
ldr q16,[x15]
ldr d17,[x15,#16]
stur q16,[x1,#29]
stur d17,[x1,#45]
str q18,[x1]
str d18,[x1,#16]
ldr q16,[x16]
ldr d17,[x16,#16]
stur q16,[x2,#29]
stur d17,[x2,#45]
str q18,[x2]
str d18,[x2,#16]
ldr q16,[x17]
ldr d17,[x17,#16]
stur q16,[x3,#29]
stur d17,[x3,#45]
str q18,[x3]
str d18,[x3,#16]
ldp x19,x20,[sp,#16]
ldp x21,x22,[sp,#32]
ldp x23,x24,[sp,#48]
ldp x25,x26,[sp,#64]
ldp x27,x28,[sp,#80]
ldp d8,d9,[sp,#96]
ldp d10,d11,[sp,#112]
ldp d12,d13,[sp,#128]
ldp d14,d15,[sp,#144]
ldp x29,x30,[sp],#160
ret
// Computes the first targets of the first four shoes. w0 is the seed.
.text
.globl _prepare_shuffle
.p2align 4
_prepare_shuffle:
  adrp x9, targets@PAGE
  add x9, x9, targets@PAGEOFF
  mov w2, #(STEP & 0xffff)
  movk w2, #((STEP >> 16) & 0xffff), lsl #16
  mov w3, #0xaaad
  movk w3, #0x21f0, lsl #16
  mov w4, #0x2d97
  movk w4, #0x735a, lsl #16
  mov w5, #391
  mul w5, w5, w2
  mov x10, #0
1:
  add x11, x9, x10, lsl #4
  mov x12, #416
2:
  add w0, w0, w2
  eor w6, w0, w0, lsr #16
  mul w6, w6, w3
  eor w6, w6, w6, lsr #15
  mul w6, w6, w4
  eor w6, w6, w6, lsr #15
  umull x6, w6, w12
  lsr x6, x6, #32
  strh w6, [x11], #2
  sub x12, x12, #1
  tst x12, #7
  b.ne 2b
  add x11, x11, #48
  cmp x12, #392
  b.ne 2b
  add w0, w0, w5
  add x10, x10, #1
  cmp x10, #4
  b.ne 1b
  ret

.section __TEXT,__const
.p2align 6
consts:
.long 1936384785,295853258,2950289027,1309757500
.long 2027808484,2027808484,2027808484,2027808484
.long 4055616968,4055616968,4055616968,4055616968
.long 569420461,569420461,569420461,569420461
.long 1935289751,1935289751,1935289751,1935289751
.long 12845056,12812288,12779520,12746752
.long 12713984,12681216,12648448,12615680
.long 262144,262144,262144,262144
.long 2147483648,2147483648,2147483648,2147483648
.long 208,207,206,205
.long 207,206,205,204
.long 4,4,4,4
.long 13631488,13598720,13565952,13533184
.long 13500416,13467648,13434880,13402112
.p2align 6
fresh:
.rept 32
.byte 1,2,3,4,5,6,7,8,9,10,10,10,10
.endr
.zerofill __DATA,__bss,targets,49*64,7
.zerofill __DATA,__bss,decks,4*SHOE_SIZE,7

.text
.globl _finish_shuffle
.p2align 4
_finish_shuffle:
  strb wzr, [x0, #SHOE_UNFINISHED]
  ldr w1, [x0, #SHOE_SEED]
  mov w2, #(READY_CARDS * STEP & 0xffff)
  movk w2, #((READY_CARDS * STEP >> 16) & 0xffff), lsl #16
  add w1, w1, w2
  mov w2, #(STEP & 0xffff)
  movk w2, #((STEP >> 16) & 0xffff), lsl #16
  mov w3, #0xaaad
  movk w3, #0x21f0, lsl #16
  mov w4, #0x2d97
  movk w4, #0x735a, lsl #16
  add x9, x0, #SHOE_REST
  add x0, x0, #READY_CARDS
  mov x5, #(DECK_CARDS - READY_CARDS)
1:
  add w1, w1, w2
  eor w6, w1, w1, lsr #16
  mul w6, w6, w3
  eor w6, w6, w6, lsr #15
  mul w6, w6, w4
  eor w6, w6, w6, lsr #15
  umull x6, w6, w5
  lsr x6, x6, #32
  sub x5, x5, #1
  ldrb w7, [x9, x5]
  ldrb w8, [x9, x6]
  strb w7, [x9, x6]
  strb w8, [x0], #1
  cbnz x5, 1b
  ret

