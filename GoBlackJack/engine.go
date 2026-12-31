//go:build goexperiment.simd

package main

import (
	"math/bits"
	"os"
	"simd/archsimd"
	"strconv"
	"unsafe"
)

const (
	cards      = 416
	cut        = 52
	seats      = 5
	dealer     = 5
	lanes      = 128
	groups     = lanes / 16
	half       = 4
	shoe       = 448
	groupSize  = 1024
	ready      = 384
	ahead      = 3
	shoeRounds = 31
	bet        = 10
	betUnit    = 5
	softOffset = 20
	doubledOff = 32
	splitOff   = 72
	drawing    = 128
	bust       = 63
	doubledBit = 64
	resplit    = 255
	rowsShift  = 12
	step       = 0x9e3779b9
)

type (
	P  = unsafe.Pointer
	V  = archsimd.Uint8x16
	W  = archsimd.Uint16x8
	A  = [16]uint8
	H  = [16]uint16
	AH = [8]uint16
)

type Group struct {
	cards                                [16]V
	hard, soft, splits, doubles          V
	count, bet, live, rounds             V
	state, extraNeeded, extraCount, _    V
	pos0, pos1, end0, end1, last0, last1 W
	result                               [6]struct{ score, stake V }
}

type arena struct {
	groups [groups][groupSize]byte
	shoes  [lanes*shoe + 64]byte
	seeds  [lanes]uint32
	next   [11 << rowsShift]byte
	decks  [4 * shoe]byte
	target [(ready + ahead*8) * 8]byte
	extra  [lanes * 21][2]int64
}

var space [unsafe.Sizeof(arena{}) + 128]byte
var totals [seats]int64

const (
	p2 = 1 << iota
	p3
	p4
	p6
	p7
	p8
	p9
	pa
)
const (
	h9 = 1 << iota
	h10
	h11
	s13
	s15
	s17
	s18
)

type K struct{ splitRanks, rankBits, hilo, ace11, n1, n2, n4, n11, n12, n139, n7, n32, n184, n246, n255, n17, n21, hardLimits, softLimits, doubleHands, handBits, n52 A }

var k = K{
	splitRanks: A{0, pa | p8, pa | p9 | p8 | p7 | p6 | p3 | p2, pa | p9 | p8 | p7 | p6 | p3 | p2,
		pa | p9 | p8 | p7 | p6 | p3 | p2, pa | p9 | p8 | p7 | p6 | p4 | p3 | p2,
		pa | p9 | p8 | p7 | p6 | p4 | p3 | p2, pa | p8 | p7 | p3 | p2, pa | p9 | p8, pa | p9 | p8, pa | p8},
	rankBits:   A{0, pa, p2, p3, p4, 0, p6, p7, p8, p9},
	hilo:       A{0, 255, 1, 1, 1, 1, 1, 0, 0, 0, 255},
	ace11:      A{0, 11},
	n1:         A{1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1},
	n2:         A{2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2},
	n4:         A{4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4},
	n11:        A{11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11},
	n12:        A{12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12},
	n139:       A{139, 139, 139, 139, 139, 139, 139, 139, 139, 139, 139, 139, 139, 139, 139, 139},
	n7:         A{7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7},
	n32:        A{32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32},
	n184:       A{184, 184, 184, 184, 184, 184, 184, 184, 184, 184, 184, 184, 184, 184, 184, 184},
	n246:       A{246, 246, 246, 246, 246, 246, 246, 246, 246, 246, 246, 246, 246, 246, 246, 246},
	n255:       A{255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255},
	n17:        A{17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17},
	n21:        A{21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21},
	hardLimits: A{17, 17, 13, 13, 12, 12, 12, 17, 17, 17, 17},
	softLimits: A{7, 9, 8, 8, 8, 8, 8, 8, 8, 9, 9},
	doubleHands: A{0, 0, h11 | h10, h11 | h10 | h9 | s18 | s17, h11 | h10 | h9 | s18 | s17 | s15,
		h11 | h10 | h9 | s18 | s17 | s15 | s13, h11 | h10 | h9 | s18 | s17 | s15 | s13,
		h11 | h10, h11 | h10, h11 | h10, h11},
	handBits: A{s13, s13, s15, s15, s17, s18, 0, 0, 0, 0, 0, 0, 0, h9, h10, h11},
	n52:      A{52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52},
}

var (
	head   = [32]uint8{255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255}
	first  = [4]uint32{step & 0xffffffff, 2 * step & 0xffffffff, 3 * step & 0xffffffff, 4 * step & 0xffffffff}
	range0 = [4]uint32{416 - ahead*8, 415 - ahead*8, 414 - ahead*8, 413 - ahead*8}
	range1 = [4]uint32{412 - ahead*8, 411 - ahead*8, 410 - ahead*8, 409 - ahead*8}
	range2 = [4]uint32{416, 415, 414, 413}
	range3 = [4]uint32{412, 411, 410, 409}
)

func buildNext(out P) {
	for up := 0; up < 11; up++ {
		hard, soft, doubles, over := int(k.hardLimits[up]), int(k.softLimits[up]), k.doubleHands[up], bust
		if up == 0 {
			over = 0
		}
		for state := 0; state < drawing; state++ {
			*(*V)(unsafe.Add(out, state*16)) = archsimd.BroadcastUint8x16(uint8(state))
		}
		for state := 2; state <= splitOff+softOffset+2; state++ {
			row := unsafe.Add(out, (drawing+state)*16)
			split := state >= splitOff+4
			doubled := !split && state >= doubledOff
			start, rank := state, 0
			if split {
				rank = (state - splitOff) / 2
				start = rank
				if state == splitOff+softOffset+2 {
					start, rank = 1, 0
				} else if state&1 != 0 {
					rank = 0
				}
			} else if doubled {
				start -= doubledOff
			}
			hasAce := start > softOffset+1
			if split {
				hasAce = start == 1
			} else if hasAce {
				start -= softOffset
			}
			for card := 1; card < 11; card++ {
				total := start + card
				ace := (hasAce || card == 1) && total <= 11
				value, limit, slot := total, hard, total+4
				if ace {
					value, limit, slot = total+10, soft, total-3
				}
				if total > 21 {
					value = over
				}
				next := value
				index := total | drawing
				if ace {
					index += softOffset
				}
				if split && card == rank {
					next = resplit
				} else if split && start == 1 {
				} else if split && slot >= 0 && slot < 16 && k.handBits[slot]&doubles != 0 {
					next = index + doubledOff
				} else if doubled {
					next = value | doubledBit
				} else if total < limit {
					next = index
				}
				*(*uint8)(unsafe.Add(row, card)) = uint8(next)
			}
		}
		out = unsafe.Add(out, 1<<rowsShift)
	}
}

func shuffleFour(s0, s1, s2, s3, d0, p P, seed uint32) {
	m1, m2 := archsimd.BroadcastUint32x4(0x21f0aaad), archsimd.BroadcastUint32x4(0x735a2d97)
	step4, eight := archsimd.BroadcastUint32x4(4*step&0xffffffff), archsimd.BroadcastUint32x4(8)
	by16, by15 := archsimd.BroadcastInt32x4(-16), archsimd.BroadcastInt32x4(-15)
	ra, rb, t0 := archsimd.LoadUint32x4Array(&range0), archsimd.LoadUint32x4Array(&range1), archsimd.LoadUint32x4Array(&first).Add(archsimd.BroadcastUint32x4(seed+ahead*8*step&0xffffffff))
	next := archsimd.BroadcastUint32x4(415 * step & 0xffffffff)
	t1 := t0.Add(next)
	t2 := t1.Add(next)
	t3 := t2.Add(next)
	d1, d2, d3 := unsafe.Add(d0, shoe), unsafe.Add(d0, 2*shoe), unsafe.Add(d0, 3*shoe)
	*(*[cards]uint8)(d0) = fresh
	*(*[cards]uint8)(d1) = fresh
	*(*[cards]uint8)(d2) = fresh
	*(*[cards]uint8)(d3) = fresh
	*(*[ahead * 64]uint8)(p) = *(*[ahead * 64]uint8)(unsafe.Add(p, ready*8))
	top := unsafe.Add(d0, cards-8)
	i := uintptr(0)
	var x0, x1, x2, x3 uint64
	var q *uint8
	var m uint8
	var r0, r1, r2, r3, q0, q1, q2, q3 uint64
	for i != ready-ahead*8 {
		r0, q0 = *(*uint64)(unsafe.Add(p, 0)), *(*uint64)(unsafe.Add(p, 8))
		r1, q1 = *(*uint64)(unsafe.Add(p, 16)), *(*uint64)(unsafe.Add(p, 24))
		r2, q2 = *(*uint64)(unsafe.Add(p, 32)), *(*uint64)(unsafe.Add(p, 40))
		r3, q3 = *(*uint64)(unsafe.Add(p, 48)), *(*uint64)(unsafe.Add(p, 56))
		c0 := t0.Add(step4)
		a0 := t0.Xor(t0.Shift(by16))
		q = (*uint8)(unsafe.Add(d0, uintptr(r0&0xffff)))
		x0 = uint64(*q)
		m = *(*uint8)(unsafe.Add(top, 7))
		*q = m
		b0 := c0.Xor(c0.Shift(by16))
		t0 = c0.Add(step4)
		a0 = a0.Mul(m1)
		q = (*uint8)(unsafe.Add(d1, uintptr(r1&0xffff)))
		x1 = uint64(*q)
		m = *(*uint8)(unsafe.Add(top, 455))
		*q = m
		b0 = b0.Mul(m1)
		a0 = a0.Xor(a0.Shift(by15))
		b0 = b0.Xor(b0.Shift(by15))
		q = (*uint8)(unsafe.Add(d2, uintptr(r2&0xffff)))
		x2 = uint64(*q)
		m = *(*uint8)(unsafe.Add(top, 903))
		*q = m
		a0 = a0.Mul(m2)
		b0 = b0.Mul(m2)
		q = (*uint8)(unsafe.Add(d3, uintptr(r3&0xffff)))
		x3 = uint64(*q)
		m = *(*uint8)(unsafe.Add(top, 1351))
		*q = m
		a0 = a0.Xor(a0.Shift(by15))
		b0 = b0.Xor(b0.Shift(by15))
		e0 := a0.MulWidenLo(ra).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d0, uintptr(r0>>16&0xffff)))
		x0 |= uint64(*q) << 8
		m = *(*uint8)(unsafe.Add(top, 6))
		*q = m
		f0 := a0.HiToLo().MulWidenLo(ra.HiToLo()).ReshapeToUint32s()
		g0 := b0.MulWidenLo(rb).ReshapeToUint32s()
		h0 := b0.HiToLo().MulWidenLo(rb.HiToLo()).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d1, uintptr(r1>>16&0xffff)))
		x1 |= uint64(*q) << 8
		m = *(*uint8)(unsafe.Add(top, 454))
		*q = m
		u0 := e0.ConcatOdd(f0).ReshapeToUint16s()
		v0 := g0.ConcatOdd(h0).ReshapeToUint16s()
		u0.ConcatEven(v0).StoreArray((*AH)(unsafe.Add(p, 192)))
		q = (*uint8)(unsafe.Add(d2, uintptr(r2>>16&0xffff)))
		x2 |= uint64(*q) << 8
		m = *(*uint8)(unsafe.Add(top, 902))
		*q = m
		c1 := t1.Add(step4)
		a1 := t1.Xor(t1.Shift(by16))
		q = (*uint8)(unsafe.Add(d3, uintptr(r3>>16&0xffff)))
		x3 |= uint64(*q) << 8
		m = *(*uint8)(unsafe.Add(top, 1350))
		*q = m
		b1 := c1.Xor(c1.Shift(by16))
		t1 = c1.Add(step4)
		a1 = a1.Mul(m1)
		q = (*uint8)(unsafe.Add(d0, uintptr(r0>>32&0xffff)))
		x0 |= uint64(*q) << 16
		m = *(*uint8)(unsafe.Add(top, 5))
		*q = m
		b1 = b1.Mul(m1)
		a1 = a1.Xor(a1.Shift(by15))
		b1 = b1.Xor(b1.Shift(by15))
		q = (*uint8)(unsafe.Add(d1, uintptr(r1>>32&0xffff)))
		x1 |= uint64(*q) << 16
		m = *(*uint8)(unsafe.Add(top, 453))
		*q = m
		a1 = a1.Mul(m2)
		b1 = b1.Mul(m2)
		q = (*uint8)(unsafe.Add(d2, uintptr(r2>>32&0xffff)))
		x2 |= uint64(*q) << 16
		m = *(*uint8)(unsafe.Add(top, 901))
		*q = m
		a1 = a1.Xor(a1.Shift(by15))
		b1 = b1.Xor(b1.Shift(by15))
		e1 := a1.MulWidenLo(ra).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d3, uintptr(r3>>32&0xffff)))
		x3 |= uint64(*q) << 16
		m = *(*uint8)(unsafe.Add(top, 1349))
		*q = m
		f1 := a1.HiToLo().MulWidenLo(ra.HiToLo()).ReshapeToUint32s()
		g1 := b1.MulWidenLo(rb).ReshapeToUint32s()
		h1 := b1.HiToLo().MulWidenLo(rb.HiToLo()).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d0, uintptr(r0>>48)))
		x0 |= uint64(*q) << 24
		m = *(*uint8)(unsafe.Add(top, 4))
		*q = m
		u1 := e1.ConcatOdd(f1).ReshapeToUint16s()
		v1 := g1.ConcatOdd(h1).ReshapeToUint16s()
		u1.ConcatEven(v1).StoreArray((*AH)(unsafe.Add(p, 208)))
		q = (*uint8)(unsafe.Add(d1, uintptr(r1>>48)))
		x1 |= uint64(*q) << 24
		m = *(*uint8)(unsafe.Add(top, 452))
		*q = m
		c2 := t2.Add(step4)
		a2 := t2.Xor(t2.Shift(by16))
		q = (*uint8)(unsafe.Add(d2, uintptr(r2>>48)))
		x2 |= uint64(*q) << 24
		m = *(*uint8)(unsafe.Add(top, 900))
		*q = m
		b2 := c2.Xor(c2.Shift(by16))
		t2 = c2.Add(step4)
		a2 = a2.Mul(m1)
		q = (*uint8)(unsafe.Add(d3, uintptr(r3>>48)))
		x3 |= uint64(*q) << 24
		m = *(*uint8)(unsafe.Add(top, 1348))
		*q = m
		b2 = b2.Mul(m1)
		a2 = a2.Xor(a2.Shift(by15))
		b2 = b2.Xor(b2.Shift(by15))
		q = (*uint8)(unsafe.Add(d0, uintptr(q0&0xffff)))
		x0 |= uint64(*q) << 32
		m = *(*uint8)(unsafe.Add(top, 3))
		*q = m
		a2 = a2.Mul(m2)
		b2 = b2.Mul(m2)
		q = (*uint8)(unsafe.Add(d1, uintptr(q1&0xffff)))
		x1 |= uint64(*q) << 32
		m = *(*uint8)(unsafe.Add(top, 451))
		*q = m
		a2 = a2.Xor(a2.Shift(by15))
		b2 = b2.Xor(b2.Shift(by15))
		e2 := a2.MulWidenLo(ra).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d2, uintptr(q2&0xffff)))
		x2 |= uint64(*q) << 32
		m = *(*uint8)(unsafe.Add(top, 899))
		*q = m
		f2 := a2.HiToLo().MulWidenLo(ra.HiToLo()).ReshapeToUint32s()
		g2 := b2.MulWidenLo(rb).ReshapeToUint32s()
		h2 := b2.HiToLo().MulWidenLo(rb.HiToLo()).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d3, uintptr(q3&0xffff)))
		x3 |= uint64(*q) << 32
		m = *(*uint8)(unsafe.Add(top, 1347))
		*q = m
		u2 := e2.ConcatOdd(f2).ReshapeToUint16s()
		v2 := g2.ConcatOdd(h2).ReshapeToUint16s()
		u2.ConcatEven(v2).StoreArray((*AH)(unsafe.Add(p, 224)))
		q = (*uint8)(unsafe.Add(d0, uintptr(q0>>16&0xffff)))
		x0 |= uint64(*q) << 40
		m = *(*uint8)(unsafe.Add(top, 2))
		*q = m
		c3 := t3.Add(step4)
		a3 := t3.Xor(t3.Shift(by16))
		q = (*uint8)(unsafe.Add(d1, uintptr(q1>>16&0xffff)))
		x1 |= uint64(*q) << 40
		m = *(*uint8)(unsafe.Add(top, 450))
		*q = m
		b3 := c3.Xor(c3.Shift(by16))
		t3 = c3.Add(step4)
		a3 = a3.Mul(m1)
		q = (*uint8)(unsafe.Add(d2, uintptr(q2>>16&0xffff)))
		x2 |= uint64(*q) << 40
		m = *(*uint8)(unsafe.Add(top, 898))
		*q = m
		b3 = b3.Mul(m1)
		a3 = a3.Xor(a3.Shift(by15))
		b3 = b3.Xor(b3.Shift(by15))
		q = (*uint8)(unsafe.Add(d3, uintptr(q3>>16&0xffff)))
		x3 |= uint64(*q) << 40
		m = *(*uint8)(unsafe.Add(top, 1346))
		*q = m
		a3 = a3.Mul(m2)
		b3 = b3.Mul(m2)
		q = (*uint8)(unsafe.Add(d0, uintptr(q0>>32&0xffff)))
		x0 |= uint64(*q) << 48
		m = *(*uint8)(unsafe.Add(top, 1))
		*q = m
		a3 = a3.Xor(a3.Shift(by15))
		b3 = b3.Xor(b3.Shift(by15))
		e3 := a3.MulWidenLo(ra).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d1, uintptr(q1>>32&0xffff)))
		x1 |= uint64(*q) << 48
		m = *(*uint8)(unsafe.Add(top, 449))
		*q = m
		f3 := a3.HiToLo().MulWidenLo(ra.HiToLo()).ReshapeToUint32s()
		g3 := b3.MulWidenLo(rb).ReshapeToUint32s()
		h3 := b3.HiToLo().MulWidenLo(rb.HiToLo()).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d2, uintptr(q2>>32&0xffff)))
		x2 |= uint64(*q) << 48
		m = *(*uint8)(unsafe.Add(top, 897))
		*q = m
		u3 := e3.ConcatOdd(f3).ReshapeToUint16s()
		v3 := g3.ConcatOdd(h3).ReshapeToUint16s()
		u3.ConcatEven(v3).StoreArray((*AH)(unsafe.Add(p, 240)))
		q = (*uint8)(unsafe.Add(d3, uintptr(q3>>32&0xffff)))
		x3 |= uint64(*q) << 48
		m = *(*uint8)(unsafe.Add(top, 1345))
		*q = m
		q = (*uint8)(unsafe.Add(d0, uintptr(q0>>48)))
		x0 |= uint64(*q) << 56
		m = *(*uint8)(top)
		*q = m
		q = (*uint8)(unsafe.Add(d1, uintptr(q1>>48)))
		x1 |= uint64(*q) << 56
		m = *(*uint8)(unsafe.Add(top, 448))
		*q = m
		q = (*uint8)(unsafe.Add(d2, uintptr(q2>>48)))
		x2 |= uint64(*q) << 56
		m = *(*uint8)(unsafe.Add(top, 896))
		*q = m
		q = (*uint8)(unsafe.Add(d3, uintptr(q3>>48)))
		x3 |= uint64(*q) << 56
		m = *(*uint8)(unsafe.Add(top, 1344))
		*q = m
		ra, rb = ra.Sub(eight), rb.Sub(eight)
		*(*uint64)(unsafe.Add(s0, i)) = x0
		*(*uint64)(unsafe.Add(s1, i)) = x1
		*(*uint64)(unsafe.Add(s2, i)) = x2
		*(*uint64)(unsafe.Add(s3, i)) = x3
		i += 8
		top = unsafe.Add(top, -8)
		p = unsafe.Add(p, 64)
	}
	ra, rb = archsimd.LoadUint32x4Array(&range2), archsimd.LoadUint32x4Array(&range3)
	jump := archsimd.BroadcastUint32x4((4*415 - ready) * step & 0xffffffff)
	t0, t1, t2, t3 = t0.Add(jump), t1.Add(jump), t2.Add(jump), t3.Add(jump)
	for i != ready {
		r0, q0 = *(*uint64)(unsafe.Add(p, 0)), *(*uint64)(unsafe.Add(p, 8))
		r1, q1 = *(*uint64)(unsafe.Add(p, 16)), *(*uint64)(unsafe.Add(p, 24))
		r2, q2 = *(*uint64)(unsafe.Add(p, 32)), *(*uint64)(unsafe.Add(p, 40))
		r3, q3 = *(*uint64)(unsafe.Add(p, 48)), *(*uint64)(unsafe.Add(p, 56))
		c0 := t0.Add(step4)
		a0 := t0.Xor(t0.Shift(by16))
		q = (*uint8)(unsafe.Add(d0, uintptr(r0&0xffff)))
		x0 = uint64(*q)
		m = *(*uint8)(unsafe.Add(top, 7))
		*q = m
		b0 := c0.Xor(c0.Shift(by16))
		t0 = c0.Add(step4)
		a0 = a0.Mul(m1)
		q = (*uint8)(unsafe.Add(d1, uintptr(r1&0xffff)))
		x1 = uint64(*q)
		m = *(*uint8)(unsafe.Add(top, 455))
		*q = m
		b0 = b0.Mul(m1)
		a0 = a0.Xor(a0.Shift(by15))
		b0 = b0.Xor(b0.Shift(by15))
		q = (*uint8)(unsafe.Add(d2, uintptr(r2&0xffff)))
		x2 = uint64(*q)
		m = *(*uint8)(unsafe.Add(top, 903))
		*q = m
		a0 = a0.Mul(m2)
		b0 = b0.Mul(m2)
		q = (*uint8)(unsafe.Add(d3, uintptr(r3&0xffff)))
		x3 = uint64(*q)
		m = *(*uint8)(unsafe.Add(top, 1351))
		*q = m
		a0 = a0.Xor(a0.Shift(by15))
		b0 = b0.Xor(b0.Shift(by15))
		e0 := a0.MulWidenLo(ra).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d0, uintptr(r0>>16&0xffff)))
		x0 |= uint64(*q) << 8
		m = *(*uint8)(unsafe.Add(top, 6))
		*q = m
		f0 := a0.HiToLo().MulWidenLo(ra.HiToLo()).ReshapeToUint32s()
		g0 := b0.MulWidenLo(rb).ReshapeToUint32s()
		h0 := b0.HiToLo().MulWidenLo(rb.HiToLo()).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d1, uintptr(r1>>16&0xffff)))
		x1 |= uint64(*q) << 8
		m = *(*uint8)(unsafe.Add(top, 454))
		*q = m
		u0 := e0.ConcatOdd(f0).ReshapeToUint16s()
		v0 := g0.ConcatOdd(h0).ReshapeToUint16s()
		u0.ConcatEven(v0).StoreArray((*AH)(unsafe.Add(p, 192)))
		q = (*uint8)(unsafe.Add(d2, uintptr(r2>>16&0xffff)))
		x2 |= uint64(*q) << 8
		m = *(*uint8)(unsafe.Add(top, 902))
		*q = m
		c1 := t1.Add(step4)
		a1 := t1.Xor(t1.Shift(by16))
		q = (*uint8)(unsafe.Add(d3, uintptr(r3>>16&0xffff)))
		x3 |= uint64(*q) << 8
		m = *(*uint8)(unsafe.Add(top, 1350))
		*q = m
		b1 := c1.Xor(c1.Shift(by16))
		t1 = c1.Add(step4)
		a1 = a1.Mul(m1)
		q = (*uint8)(unsafe.Add(d0, uintptr(r0>>32&0xffff)))
		x0 |= uint64(*q) << 16
		m = *(*uint8)(unsafe.Add(top, 5))
		*q = m
		b1 = b1.Mul(m1)
		a1 = a1.Xor(a1.Shift(by15))
		b1 = b1.Xor(b1.Shift(by15))
		q = (*uint8)(unsafe.Add(d1, uintptr(r1>>32&0xffff)))
		x1 |= uint64(*q) << 16
		m = *(*uint8)(unsafe.Add(top, 453))
		*q = m
		a1 = a1.Mul(m2)
		b1 = b1.Mul(m2)
		q = (*uint8)(unsafe.Add(d2, uintptr(r2>>32&0xffff)))
		x2 |= uint64(*q) << 16
		m = *(*uint8)(unsafe.Add(top, 901))
		*q = m
		a1 = a1.Xor(a1.Shift(by15))
		b1 = b1.Xor(b1.Shift(by15))
		e1 := a1.MulWidenLo(ra).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d3, uintptr(r3>>32&0xffff)))
		x3 |= uint64(*q) << 16
		m = *(*uint8)(unsafe.Add(top, 1349))
		*q = m
		f1 := a1.HiToLo().MulWidenLo(ra.HiToLo()).ReshapeToUint32s()
		g1 := b1.MulWidenLo(rb).ReshapeToUint32s()
		h1 := b1.HiToLo().MulWidenLo(rb.HiToLo()).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d0, uintptr(r0>>48)))
		x0 |= uint64(*q) << 24
		m = *(*uint8)(unsafe.Add(top, 4))
		*q = m
		u1 := e1.ConcatOdd(f1).ReshapeToUint16s()
		v1 := g1.ConcatOdd(h1).ReshapeToUint16s()
		u1.ConcatEven(v1).StoreArray((*AH)(unsafe.Add(p, 208)))
		q = (*uint8)(unsafe.Add(d1, uintptr(r1>>48)))
		x1 |= uint64(*q) << 24
		m = *(*uint8)(unsafe.Add(top, 452))
		*q = m
		c2 := t2.Add(step4)
		a2 := t2.Xor(t2.Shift(by16))
		q = (*uint8)(unsafe.Add(d2, uintptr(r2>>48)))
		x2 |= uint64(*q) << 24
		m = *(*uint8)(unsafe.Add(top, 900))
		*q = m
		b2 := c2.Xor(c2.Shift(by16))
		t2 = c2.Add(step4)
		a2 = a2.Mul(m1)
		q = (*uint8)(unsafe.Add(d3, uintptr(r3>>48)))
		x3 |= uint64(*q) << 24
		m = *(*uint8)(unsafe.Add(top, 1348))
		*q = m
		b2 = b2.Mul(m1)
		a2 = a2.Xor(a2.Shift(by15))
		b2 = b2.Xor(b2.Shift(by15))
		q = (*uint8)(unsafe.Add(d0, uintptr(q0&0xffff)))
		x0 |= uint64(*q) << 32
		m = *(*uint8)(unsafe.Add(top, 3))
		*q = m
		a2 = a2.Mul(m2)
		b2 = b2.Mul(m2)
		q = (*uint8)(unsafe.Add(d1, uintptr(q1&0xffff)))
		x1 |= uint64(*q) << 32
		m = *(*uint8)(unsafe.Add(top, 451))
		*q = m
		a2 = a2.Xor(a2.Shift(by15))
		b2 = b2.Xor(b2.Shift(by15))
		e2 := a2.MulWidenLo(ra).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d2, uintptr(q2&0xffff)))
		x2 |= uint64(*q) << 32
		m = *(*uint8)(unsafe.Add(top, 899))
		*q = m
		f2 := a2.HiToLo().MulWidenLo(ra.HiToLo()).ReshapeToUint32s()
		g2 := b2.MulWidenLo(rb).ReshapeToUint32s()
		h2 := b2.HiToLo().MulWidenLo(rb.HiToLo()).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d3, uintptr(q3&0xffff)))
		x3 |= uint64(*q) << 32
		m = *(*uint8)(unsafe.Add(top, 1347))
		*q = m
		u2 := e2.ConcatOdd(f2).ReshapeToUint16s()
		v2 := g2.ConcatOdd(h2).ReshapeToUint16s()
		u2.ConcatEven(v2).StoreArray((*AH)(unsafe.Add(p, 224)))
		q = (*uint8)(unsafe.Add(d0, uintptr(q0>>16&0xffff)))
		x0 |= uint64(*q) << 40
		m = *(*uint8)(unsafe.Add(top, 2))
		*q = m
		c3 := t3.Add(step4)
		a3 := t3.Xor(t3.Shift(by16))
		q = (*uint8)(unsafe.Add(d1, uintptr(q1>>16&0xffff)))
		x1 |= uint64(*q) << 40
		m = *(*uint8)(unsafe.Add(top, 450))
		*q = m
		b3 := c3.Xor(c3.Shift(by16))
		t3 = c3.Add(step4)
		a3 = a3.Mul(m1)
		q = (*uint8)(unsafe.Add(d2, uintptr(q2>>16&0xffff)))
		x2 |= uint64(*q) << 40
		m = *(*uint8)(unsafe.Add(top, 898))
		*q = m
		b3 = b3.Mul(m1)
		a3 = a3.Xor(a3.Shift(by15))
		b3 = b3.Xor(b3.Shift(by15))
		q = (*uint8)(unsafe.Add(d3, uintptr(q3>>16&0xffff)))
		x3 |= uint64(*q) << 40
		m = *(*uint8)(unsafe.Add(top, 1346))
		*q = m
		a3 = a3.Mul(m2)
		b3 = b3.Mul(m2)
		q = (*uint8)(unsafe.Add(d0, uintptr(q0>>32&0xffff)))
		x0 |= uint64(*q) << 48
		m = *(*uint8)(unsafe.Add(top, 1))
		*q = m
		a3 = a3.Xor(a3.Shift(by15))
		b3 = b3.Xor(b3.Shift(by15))
		e3 := a3.MulWidenLo(ra).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d1, uintptr(q1>>32&0xffff)))
		x1 |= uint64(*q) << 48
		m = *(*uint8)(unsafe.Add(top, 449))
		*q = m
		f3 := a3.HiToLo().MulWidenLo(ra.HiToLo()).ReshapeToUint32s()
		g3 := b3.MulWidenLo(rb).ReshapeToUint32s()
		h3 := b3.HiToLo().MulWidenLo(rb.HiToLo()).ReshapeToUint32s()
		q = (*uint8)(unsafe.Add(d2, uintptr(q2>>32&0xffff)))
		x2 |= uint64(*q) << 48
		m = *(*uint8)(unsafe.Add(top, 897))
		*q = m
		u3 := e3.ConcatOdd(f3).ReshapeToUint16s()
		v3 := g3.ConcatOdd(h3).ReshapeToUint16s()
		u3.ConcatEven(v3).StoreArray((*AH)(unsafe.Add(p, 240)))
		q = (*uint8)(unsafe.Add(d3, uintptr(q3>>32&0xffff)))
		x3 |= uint64(*q) << 48
		m = *(*uint8)(unsafe.Add(top, 1345))
		*q = m
		q = (*uint8)(unsafe.Add(d0, uintptr(q0>>48)))
		x0 |= uint64(*q) << 56
		m = *(*uint8)(top)
		*q = m
		q = (*uint8)(unsafe.Add(d1, uintptr(q1>>48)))
		x1 |= uint64(*q) << 56
		m = *(*uint8)(unsafe.Add(top, 448))
		*q = m
		q = (*uint8)(unsafe.Add(d2, uintptr(q2>>48)))
		x2 |= uint64(*q) << 56
		m = *(*uint8)(unsafe.Add(top, 896))
		*q = m
		q = (*uint8)(unsafe.Add(d3, uintptr(q3>>48)))
		x3 |= uint64(*q) << 56
		m = *(*uint8)(unsafe.Add(top, 1344))
		*q = m
		ra, rb = ra.Sub(eight), rb.Sub(eight)
		*(*uint64)(unsafe.Add(s0, i)) = x0
		*(*uint64)(unsafe.Add(s1, i)) = x1
		*(*uint64)(unsafe.Add(s2, i)) = x2
		*(*uint64)(unsafe.Add(s3, i)) = x3
		i += 8
		top = unsafe.Add(top, -8)
		p = unsafe.Add(p, 64)
	}
	tail(unsafe.Add(s0, ready), d0)
	tail(unsafe.Add(s1, ready), d1)
	tail(unsafe.Add(s2, ready), d2)
	tail(unsafe.Add(s3, ready), d3)
}

func tail(s, d P) {
	*(*[2]V)(s) = [2]V{}
	*(*[2]V)(unsafe.Add(s, cards-ready)) = *(*[2]V)(d)
}

var fresh = func() (f [cards]uint8) {
	for i := range f {
		f[i] = uint8(min(i%13+1, 10))
	}
	return
}()

//go:noinline
func draw(state uint32, left int) int {
	state = (state ^ state>>16) * 0x21f0aaad
	state = (state ^ state>>15) * 0x735a2d97
	return int(uint64(state^state>>15) * uint64(left) >> 32)
}

func prime(targets P, seed uint32) {
	for d := range 4 {
		for i := range ahead * 8 {
			seed += step
			*(*uint16)(unsafe.Add(targets, ready*8+i>>3<<6+d<<4+i&7<<1)) = uint16(draw(seed, cards-i))
		}
		seed += (415 - ahead*8) * step & 0xffffffff
	}
}

func finishShuffle(s *[shoe]uint8, state uint32) {
	state += ready * step & 0xffffffff
	left := s[cards:shoe]
	for n := cards - ready; n > 0; n-- {
		state += step
		at := draw(state, n)
		s[cards-n] = left[at]
		left[at] = left[n-1]
	}
}

func deal(g *Group, shoes P, k *K) {
	k52 := archsimd.LoadUint8x16Array((*A)(P(&k.n52))).BitsToInt8()
	hiloTable, hardTable, softTable, splitTable, doubleTable := archsimd.LoadUint8x16Array((*A)(P(&k.hilo))), archsimd.LoadUint8x16Array((*A)(P(&k.hardLimits))), archsimd.LoadUint8x16Array((*A)(P(&k.softLimits))), archsimd.LoadUint8x16Array((*A)(P(&k.splitRanks))), archsimd.LoadUint8x16Array((*A)(P(&k.doubleHands)))
	one, eleven, twelve, zero, full := archsimd.LoadUint8x16Array((*A)(P(&k.n1))), archsimd.LoadUint8x16Array((*A)(P(&k.n11))), archsimd.LoadUint8x16Array((*A)(P(&k.n12))), V{}, archsimd.LoadUint8x16Array((*A)(P(&k.n255)))
	for i := groups; i != 0; i-- {
		count, live := g.count, g.live
		scaled0, scaled1 := count.BitsToInt8().MulWidenLo(k52), count.BitsToInt8().HiToLo().MulWidenLo(k52.HiToLo())
		left0, left1 := g.end0.Sub(g.pos0), g.end1.Sub(g.pos1)
		q0 := scaled0.ExtendLo4ToInt32().ConvertToFloat32().Div(left0.ExtendLo4ToUint32().ConvertToFloat32()).ConvertToInt32().ToBits().ReshapeToUint16s()
		q1 := scaled0.HiToLo().ExtendLo4ToInt32().ConvertToFloat32().Div(left0.HiToLo().ExtendLo4ToUint32().ConvertToFloat32()).ConvertToInt32().ToBits().ReshapeToUint16s()
		q2 := scaled1.ExtendLo4ToInt32().ConvertToFloat32().Div(left1.ExtendLo4ToUint32().ConvertToFloat32()).ConvertToInt32().ToBits().ReshapeToUint16s()
		q3 := scaled1.HiToLo().ExtendLo4ToInt32().ConvertToFloat32().Div(left1.HiToLo().ExtendLo4ToUint32().ConvertToFloat32()).ConvertToInt32().ToBits().ReshapeToUint16s()
		g.bet = q0.ConcatEven(q1).ReshapeToUint8s().ConcatEven(q2.ConcatEven(q3).ReshapeToUint8s()).Sub(one).BitsToInt8().Max(one.BitsToInt8()).ToBits().And(live)
		pos := (*[4]uint64)(P(&g.pos0))
		p0, p1, p2, p3 := pos[0], pos[1], pos[2], pos[3]
		r0 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(uint16(p0)))))
		r1 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p0>>16&0xffff))))
		r2 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p0>>32&0xffff))))
		r3 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p0>>48))))
		r4 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(uint16(p1)))))
		r5 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p1>>16&0xffff))))
		r6 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p1>>32&0xffff))))
		r7 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p1>>48))))
		r8 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(uint16(p2)))))
		r9 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p2>>16&0xffff))))
		r10 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p2>>32&0xffff))))
		r11 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p2>>48))))
		r12 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(uint16(p3)))))
		r13 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p3>>16&0xffff))))
		r14 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p3>>32&0xffff))))
		r15 := archsimd.LoadUint8x16Array((*A)(unsafe.Add(shoes, uintptr(p3>>48))))
		t0, t1 := r0.InterleaveLo(r8), r0.InterleaveHi(r8)
		t2, t3 := r1.InterleaveLo(r9), r1.InterleaveHi(r9)
		t4, t5 := r2.InterleaveLo(r10), r2.InterleaveHi(r10)
		t6, t7 := r3.InterleaveLo(r11), r3.InterleaveHi(r11)
		t8, t9 := r4.InterleaveLo(r12), r4.InterleaveHi(r12)
		t10, t11 := r5.InterleaveLo(r13), r5.InterleaveHi(r13)
		t12, t13 := r6.InterleaveLo(r14), r6.InterleaveHi(r14)
		t14, t15 := r7.InterleaveLo(r15), r7.InterleaveHi(r15)
		r0, r1 = t0.InterleaveLo(t8), t0.InterleaveHi(t8)
		r2, r3 = t1.InterleaveLo(t9), t1.InterleaveHi(t9)
		r4, r5 = t2.InterleaveLo(t10), t2.InterleaveHi(t10)
		r6, r7 = t3.InterleaveLo(t11), t3.InterleaveHi(t11)
		r8, r9 = t4.InterleaveLo(t12), t4.InterleaveHi(t12)
		r10, r11 = t5.InterleaveLo(t13), t5.InterleaveHi(t13)
		r12, r13 = t6.InterleaveLo(t14), t6.InterleaveHi(t14)
		r14, r15 = t7.InterleaveLo(t15), t7.InterleaveHi(t15)
		t0, t1 = r0.InterleaveLo(r8), r0.InterleaveHi(r8)
		t2, t3 = r1.InterleaveLo(r9), r1.InterleaveHi(r9)
		t4, t5 = r2.InterleaveLo(r10), r2.InterleaveHi(r10)
		t6, t7 = r3.InterleaveLo(r11), r3.InterleaveHi(r11)
		t8, t9 = r4.InterleaveLo(r12), r4.InterleaveHi(r12)
		t10, t11 = r5.InterleaveLo(r13), r5.InterleaveHi(r13)
		t12, t13 = r6.InterleaveLo(r14), r6.InterleaveHi(r14)
		t14, t15 = r7.InterleaveLo(r15), r7.InterleaveHi(r15)
		r0, r1 = t0.InterleaveLo(t8), t0.InterleaveHi(t8)
		r2, r3 = t1.InterleaveLo(t9), t1.InterleaveHi(t9)
		r4, r5 = t2.InterleaveLo(t10), t2.InterleaveHi(t10)
		r6, r7 = t3.InterleaveLo(t11), t3.InterleaveHi(t11)
		r8, r9 = t4.InterleaveLo(t12), t4.InterleaveHi(t12)
		r10, r11 = t5.InterleaveLo(t13), t5.InterleaveHi(t13)
		r12, r13 = t6.InterleaveLo(t14), t6.InterleaveHi(t14)
		r14 = t7.InterleaveLo(t15)
		g.cards[0] = r0
		g.cards[1] = r1
		g.cards[2] = r2
		g.cards[3] = r3
		g.cards[4] = r4
		g.cards[5] = r5
		g.cards[6] = r6
		g.cards[7] = r7
		g.cards[8] = r8
		g.cards[9] = r9
		g.cards[10] = r10
		g.cards[11] = r11
		g.cards[12] = r12
		g.cards[13] = r13
		g.cards[14] = r14
		count = count.Add(hiloTable.LookupOrZero(r0))
		count = count.Add(hiloTable.LookupOrZero(r1))
		count = count.Add(hiloTable.LookupOrZero(r2))
		count = count.Add(hiloTable.LookupOrZero(r3))
		count = count.Add(hiloTable.LookupOrZero(r4))
		count = count.Add(hiloTable.LookupOrZero(r5))
		count = count.Add(hiloTable.LookupOrZero(r6))
		count = count.Add(hiloTable.LookupOrZero(r7))
		count = count.Add(hiloTable.LookupOrZero(r8))
		count = count.Add(hiloTable.LookupOrZero(r9))
		count = count.Add(hiloTable.LookupOrZero(r10))
		count = count.Add(hiloTable.LookupOrZero(r11))
		g.count = count
		rule := r5.OrNot(live.AndNot(r5.Add(r11).Equal(eleven).And(r5.Min(r11).Equal(one)).ToInt8x16().ToBits()))
		g.hard, g.soft, g.splits, g.doubles = hardTable.LookupOrZero(rule), softTable.LookupOrZero(rule), splitTable.LookupOrZero(rule), doubleTable.LookupOrZero(rule)
		used := live.And(twelve)
		g.pos0, g.pos1 = g.pos0.Add(used.ExtendLo8ToUint16()), g.pos1.Add(used.HiToLo().ExtendLo8ToUint16())
		g.extraNeeded, g.extraCount = full, zero
		g = (*Group)(unsafe.Add(P(g), groupSize))
	}
}

func playFirst(g *Group, k *K) uint64 {
	hiloTable, aceTable, handTable, rankTable := archsimd.LoadUint8x16Array((*A)(P(&k.hilo))), archsimd.LoadUint8x16Array((*A)(P(&k.ace11))), archsimd.LoadUint8x16Array((*A)(P(&k.handBits))), archsimd.LoadUint8x16Array((*A)(P(&k.rankBits)))
	one, two, four, spread := archsimd.LoadUint8x16Array((*A)(P(&k.n1))), archsimd.LoadUint8x16Array((*A)(P(&k.n2))), archsimd.LoadUint8x16Array((*A)(P(&k.n4))), archsimd.LoadUint8x16Array((*A)(P(&k.n139)))
	minus10, eleven, most, pairs := archsimd.LoadUint8x16Array((*A)(P(&k.n246))), archsimd.LoadUint8x16Array((*A)(P(&k.n11))), archsimd.LoadUint8x16Array((*A)(P(&k.n21))), archsimd.LoadUint8x16Array((*A)(P(&k.n184)))
	zero, acc := V{}, V{}
	for i := half; i != 0; i-- {
		first, second := g.cards[0], g.cards[6]
		total := first.Add(second)
		aces := first.Min(second).Equal(one)
		ace := eleven.Masked(aces)
		natural := total.Equal(ace)
		doubled := g.doubles.And(handTable.LookupOrZero(ace.MulAdd(spread, total.Add(four)))).Greater(zero)
		split := g.splits.And(rankTable.LookupOrZero(first.Masked(first.Equal(second)))).Greater(zero)
		special, limit := split.Or(doubled), total.Sub(doubled.ToInt8x16().ToBits())
		hard, soft := limit.IfElse(special, g.hard), limit.IfElse(special, g.soft)
		drawing := soft.IfElse(aces, hard).Greater(total)
		count := g.count
		c0, c1, c2 := g.cards[12], g.cards[13], g.cards[14]
		d0 := drawing.ToInt8x16().ToBits()
		c0 = c0.And(d0)
		total = total.Add(c0)
		ace = ace.Or(aceTable.LookupOrZero(c0))
		count = count.Add(hiloTable.LookupOrZero(c0))
		isSoft := ace.GreaterEqual(total)
		drawing = soft.IfElse(isSoft, hard).Greater(total)
		d1 := drawing.ToInt8x16().ToBits()
		c1 = c1.And(d1)
		total = total.Add(c1)
		ace = ace.Or(aceTable.LookupOrZero(c1))
		count = count.Add(hiloTable.LookupOrZero(c1))
		isSoft = ace.GreaterEqual(total)
		drawing = soft.IfElse(isSoft, hard).Greater(total)
		d2 := drawing.ToInt8x16().ToBits()
		c2 = c2.And(d2)
		total = total.Add(c2)
		ace = ace.Or(aceTable.LookupOrZero(c2))
		count = count.Add(hiloTable.LookupOrZero(c2))
		isSoft = ace.GreaterEqual(total)
		drawing = soft.IfElse(isSoft, hard).Greater(total)
		draws := d0.Add(d1).Add(d2).BitsToInt8()
		softBits := isSoft.ToInt8x16().ToBits()
		value := softBits.MulAdd(minus10, total)
		g.pos0 = g.pos0.Sub(draws.ExtendLo8ToInt16().ToBits())
		g.pos1 = g.pos1.Sub(draws.HiToLo().ExtendLo8ToInt16().ToBits())
		g.count = count
		naturalBits := natural.ToInt8x16().ToBits()
		acc = acc.MulAdd(two, split.Or(drawing).ToInt8x16().ToBits())
		g.state = split.ToInt8x16().ToBits().MulAdd(pairs, softBits.MulAdd(minus10, value))
		r := g
		r.result[0].score = value.Or(total.Greater(most).ToInt8x16().ToBits()).Sub(naturalBits)
		r.result[0].stake = four.IfElse(doubled, two.Sub(naturalBits))
		g = (*Group)(unsafe.Add(P(g), -groupSize))
	}
	n := V{}.Sub(acc).ReshapeToUint16s()
	return n.Or(n.Shift(archsimd.BroadcastInt16x8(-4))).TruncToUint8().ReshapeToUint64s().GetElem(0)
}

func playSeat(g *Group, shoes P, seat uintptr, k *K) uint64 {
	hiloTable, aceTable, handTable, rankTable := archsimd.LoadUint8x16Array((*A)(P(&k.hilo))), archsimd.LoadUint8x16Array((*A)(P(&k.ace11))), archsimd.LoadUint8x16Array((*A)(P(&k.handBits))), archsimd.LoadUint8x16Array((*A)(P(&k.rankBits)))
	one, two, four, spread := archsimd.LoadUint8x16Array((*A)(P(&k.n1))), archsimd.LoadUint8x16Array((*A)(P(&k.n2))), archsimd.LoadUint8x16Array((*A)(P(&k.n4))), archsimd.LoadUint8x16Array((*A)(P(&k.n139)))
	minus10, eleven, most, pairs := archsimd.LoadUint8x16Array((*A)(P(&k.n246))), archsimd.LoadUint8x16Array((*A)(P(&k.n11))), archsimd.LoadUint8x16Array((*A)(P(&k.n21))), archsimd.LoadUint8x16Array((*A)(P(&k.n184)))
	zero, acc := V{}, V{}
	for i := half; i != 0; i-- {
		row := unsafe.Add(P(g), seat*16)
		first, second := *(*V)(row), *(*V)(unsafe.Add(row, 96))
		total := first.Add(second)
		aces := first.Min(second).Equal(one)
		ace := eleven.Masked(aces)
		natural := total.Equal(ace)
		doubled := g.doubles.And(handTable.LookupOrZero(ace.MulAdd(spread, total.Add(four)))).Greater(zero)
		split := g.splits.And(rankTable.LookupOrZero(first.Masked(first.Equal(second)))).Greater(zero)
		special, limit := split.Or(doubled), total.Sub(doubled.ToInt8x16().ToBits())
		hard, soft := limit.IfElse(special, g.hard), limit.IfElse(special, g.soft)
		drawing := soft.IfElse(aces, hard).Greater(total)
		count := g.count
		pos := (*[4]uint64)(P(&g.pos0))
		p0, p1, p2, p3 := pos[0], pos[1], pos[2], pos[3]
		y0, z0 := uint64(*(*uint32)(unsafe.Add(shoes, uintptr(uint16(p0)))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p0>>16&0xffff))))<<32, uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p0>>32&0xffff))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p0>>48))))<<32
		u0 := archsimd.Uint64x2{}.SetElem(0, y0).SetElem(1, z0).ReshapeToUint8s()
		y1, z1 := uint64(*(*uint32)(unsafe.Add(shoes, uintptr(uint16(p1)))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p1>>16&0xffff))))<<32, uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p1>>32&0xffff))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p1>>48))))<<32
		u1 := archsimd.Uint64x2{}.SetElem(0, y1).SetElem(1, z1).ReshapeToUint8s()
		y2, z2 := uint64(*(*uint32)(unsafe.Add(shoes, uintptr(uint16(p2)))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p2>>16&0xffff))))<<32, uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p2>>32&0xffff))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p2>>48))))<<32
		u2 := archsimd.Uint64x2{}.SetElem(0, y2).SetElem(1, z2).ReshapeToUint8s()
		y3, z3 := uint64(*(*uint32)(unsafe.Add(shoes, uintptr(uint16(p3)))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p3>>16&0xffff))))<<32, uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p3>>32&0xffff))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p3>>48))))<<32
		u3 := archsimd.Uint64x2{}.SetElem(0, y3).SetElem(1, z3).ReshapeToUint8s()
		e0, e1, o0, o1 := u0.ConcatEven(u1), u2.ConcatEven(u3), u0.ConcatOdd(u1), u2.ConcatOdd(u3)
		c0, c1, c2 := e0.ConcatEven(e1), o0.ConcatEven(o1), e0.ConcatOdd(e1)
		d0 := drawing.ToInt8x16().ToBits()
		c0 = c0.And(d0)
		total = total.Add(c0)
		ace = ace.Or(aceTable.LookupOrZero(c0))
		count = count.Add(hiloTable.LookupOrZero(c0))
		isSoft := ace.GreaterEqual(total)
		drawing = soft.IfElse(isSoft, hard).Greater(total)
		d1 := drawing.ToInt8x16().ToBits()
		c1 = c1.And(d1)
		total = total.Add(c1)
		ace = ace.Or(aceTable.LookupOrZero(c1))
		count = count.Add(hiloTable.LookupOrZero(c1))
		isSoft = ace.GreaterEqual(total)
		drawing = soft.IfElse(isSoft, hard).Greater(total)
		d2 := drawing.ToInt8x16().ToBits()
		c2 = c2.And(d2)
		total = total.Add(c2)
		ace = ace.Or(aceTable.LookupOrZero(c2))
		count = count.Add(hiloTable.LookupOrZero(c2))
		isSoft = ace.GreaterEqual(total)
		drawing = soft.IfElse(isSoft, hard).Greater(total)
		draws := d0.Add(d1).Add(d2).BitsToInt8()
		softBits := isSoft.ToInt8x16().ToBits()
		value := softBits.MulAdd(minus10, total)
		g.pos0 = g.pos0.Sub(draws.ExtendLo8ToInt16().ToBits())
		g.pos1 = g.pos1.Sub(draws.HiToLo().ExtendLo8ToInt16().ToBits())
		g.count = count
		naturalBits := natural.ToInt8x16().ToBits()
		acc = acc.MulAdd(two, split.Or(drawing).ToInt8x16().ToBits())
		g.state = split.ToInt8x16().ToBits().MulAdd(pairs, softBits.MulAdd(minus10, value))
		r := (*Group)(unsafe.Add(P(g), seat*32))
		r.result[0].score = value.Or(total.Greater(most).ToInt8x16().ToBits()).Sub(naturalBits)
		r.result[0].stake = four.IfElse(doubled, two.Sub(naturalBits))
		g = (*Group)(unsafe.Add(P(g), -groupSize))
	}
	n := V{}.Sub(acc).ReshapeToUint16s()
	return n.Or(n.Shift(archsimd.BroadcastInt16x8(-4))).TruncToUint8().ReshapeToUint64s().GetElem(0)
}

func playDealer(g *Group, shoes P, k *K) uint64 {
	hiloTable, aceTable := archsimd.LoadUint8x16Array((*A)(P(&k.hilo))), archsimd.LoadUint8x16Array((*A)(P(&k.ace11)))
	one, two, seven, minus10 := archsimd.LoadUint8x16Array((*A)(P(&k.n1))), archsimd.LoadUint8x16Array((*A)(P(&k.n2))), archsimd.LoadUint8x16Array((*A)(P(&k.n7))), archsimd.LoadUint8x16Array((*A)(P(&k.n246)))
	eleven, seventeen, most, flag := archsimd.LoadUint8x16Array((*A)(P(&k.n11))), archsimd.LoadUint8x16Array((*A)(P(&k.n17))), archsimd.LoadUint8x16Array((*A)(P(&k.n21))), archsimd.LoadUint8x16Array((*A)(P(&k.n32)))
	acc := V{}
	for i := half; i != 0; i-- {
		first, second := g.cards[dealer], g.cards[dealer+seats+1]
		total := first.Add(second)
		aces := first.Min(second).Equal(one)
		ace := eleven.Masked(aces)
		natural := total.Equal(ace)
		best := g.result[0].score.Min(g.result[1].score).Min(g.result[2].score.Min(g.result[3].score)).Min(g.result[4].score).Min(g.extraNeeded.And(flag)).OrNot(g.live)
		wanted := most.GreaterEqual(best)
		hard, soft := seventeen.Masked(wanted), seven.Masked(wanted)
		drawing := soft.IfElse(aces, hard).Greater(total)
		count := g.count
		pos := (*[4]uint64)(P(&g.pos0))
		p0, p1, p2, p3 := pos[0], pos[1], pos[2], pos[3]
		y0, z0 := uint64(*(*uint32)(unsafe.Add(shoes, uintptr(uint16(p0)))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p0>>16&0xffff))))<<32, uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p0>>32&0xffff))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p0>>48))))<<32
		u0 := archsimd.Uint64x2{}.SetElem(0, y0).SetElem(1, z0).ReshapeToUint8s()
		y1, z1 := uint64(*(*uint32)(unsafe.Add(shoes, uintptr(uint16(p1)))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p1>>16&0xffff))))<<32, uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p1>>32&0xffff))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p1>>48))))<<32
		u1 := archsimd.Uint64x2{}.SetElem(0, y1).SetElem(1, z1).ReshapeToUint8s()
		y2, z2 := uint64(*(*uint32)(unsafe.Add(shoes, uintptr(uint16(p2)))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p2>>16&0xffff))))<<32, uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p2>>32&0xffff))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p2>>48))))<<32
		u2 := archsimd.Uint64x2{}.SetElem(0, y2).SetElem(1, z2).ReshapeToUint8s()
		y3, z3 := uint64(*(*uint32)(unsafe.Add(shoes, uintptr(uint16(p3)))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p3>>16&0xffff))))<<32, uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p3>>32&0xffff))))|uint64(*(*uint32)(unsafe.Add(shoes, uintptr(p3>>48))))<<32
		u3 := archsimd.Uint64x2{}.SetElem(0, y3).SetElem(1, z3).ReshapeToUint8s()
		e0, e1, o0, o1 := u0.ConcatEven(u1), u2.ConcatEven(u3), u0.ConcatOdd(u1), u2.ConcatOdd(u3)
		c0, c1, c2 := e0.ConcatEven(e1), o0.ConcatEven(o1), e0.ConcatOdd(e1)
		d0 := drawing.ToInt8x16().ToBits()
		c0 = c0.And(d0)
		total = total.Add(c0)
		ace = ace.Or(aceTable.LookupOrZero(c0))
		count = count.Add(hiloTable.LookupOrZero(c0))
		isSoft := ace.GreaterEqual(total)
		drawing = soft.IfElse(isSoft, hard).Greater(total)
		d1 := drawing.ToInt8x16().ToBits()
		c1 = c1.And(d1)
		total = total.Add(c1)
		ace = ace.Or(aceTable.LookupOrZero(c1))
		count = count.Add(hiloTable.LookupOrZero(c1))
		isSoft = ace.GreaterEqual(total)
		drawing = soft.IfElse(isSoft, hard).Greater(total)
		d2 := drawing.ToInt8x16().ToBits()
		c2 = c2.And(d2)
		total = total.Add(c2)
		ace = ace.Or(aceTable.LookupOrZero(c2))
		count = count.Add(hiloTable.LookupOrZero(c2))
		isSoft = ace.GreaterEqual(total)
		drawing = soft.IfElse(isSoft, hard).Greater(total)
		draws := d0.Add(d1).Add(d2).BitsToInt8()
		softBits := isSoft.ToInt8x16().ToBits()
		value := softBits.MulAdd(minus10, total)
		g.pos0 = g.pos0.Sub(draws.ExtendLo8ToInt16().ToBits())
		g.pos1 = g.pos1.Sub(draws.HiToLo().ExtendLo8ToInt16().ToBits())
		g.count = count
		acc = acc.MulAdd(two, drawing.ToInt8x16().ToBits())
		g.state = softBits.MulAdd(minus10, value)
		g.result[dealer].score = value.And(most.GreaterEqual(total).ToInt8x16().ToBits()).Sub(natural.ToInt8x16().ToBits())
		g = (*Group)(unsafe.Add(P(g), -groupSize))
	}
	n := V{}.Sub(acc).ReshapeToUint16s()
	return n.Or(n.Shift(archsimd.BroadcastInt16x8(-4))).TruncToUint8().ReshapeToUint64s().GetElem(0)
}

func settle(g *Group) (uint64, uint64, int) {
	var w0, w1, w2, w3, w4 archsimd.Int16x8
	zero, played, acc := V{}, V{}, V{}
	var m1 uint64
	for i := groups; ; {
		d, bet := g.result[dealer].score.BitsToInt8(), g.bet.BitsToInt8()
		x0 := g.result[0].score.BitsToInt8()
		s0 := d.Greater(x0).ToInt8x16().Sub(x0.Greater(d).ToInt8x16()).Mul(g.result[0].stake.BitsToInt8())
		w0 = w0.Add(bet.MulWidenLo(s0)).Add(bet.HiToLo().MulWidenLo(s0.HiToLo()))
		x1 := g.result[1].score.BitsToInt8()
		s1 := d.Greater(x1).ToInt8x16().Sub(x1.Greater(d).ToInt8x16()).Mul(g.result[1].stake.BitsToInt8())
		w1 = w1.Add(bet.MulWidenLo(s1)).Add(bet.HiToLo().MulWidenLo(s1.HiToLo()))
		x2 := g.result[2].score.BitsToInt8()
		s2 := d.Greater(x2).ToInt8x16().Sub(x2.Greater(d).ToInt8x16()).Mul(g.result[2].stake.BitsToInt8())
		w2 = w2.Add(bet.MulWidenLo(s2)).Add(bet.HiToLo().MulWidenLo(s2.HiToLo()))
		x3 := g.result[3].score.BitsToInt8()
		s3 := d.Greater(x3).ToInt8x16().Sub(x3.Greater(d).ToInt8x16()).Mul(g.result[3].stake.BitsToInt8())
		w3 = w3.Add(bet.MulWidenLo(s3)).Add(bet.HiToLo().MulWidenLo(s3.HiToLo()))
		x4 := g.result[4].score.BitsToInt8()
		s4 := d.Greater(x4).ToInt8x16().Sub(x4.Greater(d).ToInt8x16()).Mul(g.result[4].stake.BitsToInt8())
		w4 = w4.Add(bet.MulWidenLo(s4)).Add(bet.HiToLo().MulWidenLo(s4.HiToLo()))
		live := g.live
		g.count = g.count.Add(g.extraCount)
		rounds := g.rounds.Add(live)
		open := g.last0.GreaterEqual(g.pos0).ToInt16x8().ToBits().ReshapeToUint8s().ConcatEven(g.last1.GreaterEqual(g.pos1).ToInt16x8().ToBits().ReshapeToUint8s()).And(live).And(rounds.Greater(zero).ToInt8x16().ToBits())
		played = played.Sub(live)
		g.live, g.rounds = open, rounds
		acc = acc.Add(acc).Sub(live.AndNot(open))
		g = (*Group)(unsafe.Add(P(g), -groupSize))
		i--
		if i == half {
			n := acc.ReshapeToUint16s()
			m1 = n.Or(n.Shift(archsimd.BroadcastInt16x8(-4))).TruncToUint8().ReshapeToUint64s().GetElem(0)
			acc = zero
		}
		if i == 0 {
			break
		}
	}
	totals[0] += int64(w0.ReduceSum())
	totals[1] += int64(w1.ReduceSum())
	totals[2] += int64(w2.ReduceSum())
	totals[3] += int64(w3.ReduceSum())
	totals[4] += int64(w4.ReduceSum())
	n := acc.ReshapeToUint16s()
	return n.Or(n.Shift(archsimd.BroadcastInt16x8(-4))).TruncToUint8().ReshapeToUint64s().GetElem(0), m1, int(played.ReduceSum())
}

func finishHands(g0, half, shoes, next P, mask uint64, seat uintptr, end P) P {
	table := archsimd.LoadUint8x16Array(&k.hilo)
	for mask != 0 {
		bit := uintptr(bits.TrailingZeros64(mask))
		left := mask & (mask - 1)
		g := unsafe.Add(half, (bit&3)*groupSize+bit>>2)
		code := uintptr(*(*uint8)(P(&(*Group)(g).state)))
		states := unsafe.Add(next, uintptr(*(*uint8)(P(&(*Group)(g).cards[dealer])))<<rowsShift)
		opening := unsafe.Add(states, code*16)
		pos := (*uint16)(unsafe.Add(g, unsafe.Offsetof(Group{}.pos0)+bit>>2))
		from := unsafe.Add(shoes, uintptr(*pos))
		out, at := end, from
		alive, pending, splits := ^uintptr(0), code>>6, 2
		tag := (uintptr(g) - uintptr(g0)) << 8
		var state uintptr
		for {
			card := uintptr(*(*uint8)(at))
			at = unsafe.Add(at, 1)
			state = uintptr(byteAt(opening, drawing*16+card))
			if state == resplit {
				if splits != 0 {
					splits--
					pending++
					continue
				}
				state = uintptr(byteAt(opening, drawing*16+16+card))
			}
			card = uintptr(*(*uint8)(at))
			at = unsafe.Add(at, state>>7)
			state = uintptr(byteAt(states, state*16+card))
			card = uintptr(*(*uint8)(at))
			at = unsafe.Add(at, state>>7)
			state = uintptr(byteAt(states, state*16+card))
			for state >= drawing {
				state = uintptr(byteAt(states, state*16+uintptr(*(*uint8)(at))))
				at = unsafe.Add(at, 1)
			}
			alive &= state
			if pending == 0 {
				break
			}
			pending--
			*(*uint32)(out) = uint32(tag + state)
			out = unsafe.Add(out, 16)
		}
		if *(*uint8)(unsafe.Add(at, -1)) == 0 && complete(g0, g, shoes, bit>>2, seat) {
			continue
		}
		mask, end = left, out
		r := unsafe.Add(g, unsafe.Offsetof(Group{}.result)+seat*32)
		*(*uint8)(r) = uint8(int64(state<<58) >> 58)
		*(*uint8)(unsafe.Add(r, 16)) = uint8(2 + state>>5&2)
		*(*uint8)(P(&(*Group)(g).extraNeeded)) &= uint8(alive)
		*pos = uint16(uintptr(at) - uintptr(shoes))
		count, taken := uint8(0), uintptr(at)-uintptr(from)
		for taken > 16 {
			count += table.LookupOrZero(archsimd.LoadUint8x16Array((*A)(from))).ReduceSum()
			from, taken = unsafe.Add(from, 16), taken-16
		}
		*(*uint8)(P(&(*Group)(g).extraCount)) += count + table.LookupOrZero(archsimd.LoadUint8x16Array((*A)(from)).And(archsimd.LoadUint8x16Array((*A)(unsafe.Add(P(&head), 16-taken))))).ReduceSum()
	}
	return end
}

//go:noinline
func complete(g0, g, shoes P, lane, seat uintptr) bool {
	n := (uintptr(g)-uintptr(g0))/groupSize*16 + lane
	s := (*[shoe]uint8)(unsafe.Add(shoes, n*shoe))
	if s[ready] != 0 {
		return false
	}
	finishShuffle(s, *(*uint32)(unsafe.Add(shoes, unsafe.Offsetof(arena{}.seeds)-unsafe.Offsetof(arena{}.shoes)+n*4)))
	pos := (*uint16)(unsafe.Add(g, unsafe.Offsetof(Group{}.pos0)+lane))
	if end := uint16(n*shoe + ready); *pos > end {
		*pos = end
		if seat != dealer && *(*uint8)(unsafe.Add(g, unsafe.Offsetof(Group{}.result)+seat*32+16)) == 4 {
			*(*uint8)(P(&(*Group)(g).state)) += doubledOff
		}
	}
	return true
}

func finishDealer(g0, half, shoes, next P, mask uint64) {
	table := archsimd.LoadUint8x16Array(&k.hilo)
	for mask != 0 {
		bit := uintptr(bits.TrailingZeros64(mask))
		g := unsafe.Add(half, (bit&3)*groupSize+bit>>2)
		state := drawing + uintptr(*(*uint8)(P(&(*Group)(g).state)))
		pos := (*uint16)(unsafe.Add(g, unsafe.Offsetof(Group{}.pos0)+bit>>2))
		from := unsafe.Add(shoes, uintptr(*pos))
		at := from
		for state >= drawing {
			state = uintptr(byteAt(next, state*16+uintptr(*(*uint8)(at))))
			at = unsafe.Add(at, 1)
		}
		if *(*uint8)(unsafe.Add(at, -1)) == 0 && complete(g0, g, shoes, bit>>2, dealer) {
			continue
		}
		mask &= mask - 1
		*(*uint8)(P(&(*Group)(g).result[dealer].score)) = uint8(state)
		*pos = uint16(uintptr(at) - uintptr(shoes))
		count, taken := uint8(0), uintptr(at)-uintptr(from)
		for taken > 16 {
			count += table.LookupOrZero(archsimd.LoadUint8x16Array((*A)(from))).ReduceSum()
			from, taken = unsafe.Add(from, 16), taken-16
		}
		*(*uint8)(P(&(*Group)(g).extraCount)) += count + table.LookupOrZero(archsimd.LoadUint8x16Array((*A)(from)).And(archsimd.LoadUint8x16Array((*A)(unsafe.Add(P(&head), 16-taken))))).ReduceSum()
	}
}

func byteAt(p P, i uintptr) uint8 { return *(*uint8)(unsafe.Add(p, i)) }

func at8(v *V, lane uintptr) *uint8 { return (*uint8)(unsafe.Add(P(v), lane)) }

func playRound(a *arena) (uint64, uint64, int) {
	g0, g1 := P(&a.groups[0]), P(&a.groups[half])
	h0, h1 := (*Group)(P(&a.groups[half-1])), (*Group)(P(&a.groups[groups-1]))
	shoes, next, extra := P(&a.shoes), P(&a.next), P(&a.extra)
	end, c := unsafe.Add(extra, 16), &k
	var ends [seats]P
	deal((*Group)(g0), shoes, c)
	m0 := playFirst(h0, c)
	m1 := playFirst(h1, c)
	for n := uintptr(1); n < seats; n++ {
		end = finishHands(g0, g0, shoes, next, m0, n-1, end)
		m0 = playSeat(h0, shoes, n, c)
		end = finishHands(g0, g1, shoes, next, m1, n-1, end)
		m1 = playSeat(h1, shoes, n, c)
		ends[n-1] = end
	}
	end = finishHands(g0, g0, shoes, next, m0, seats-1, end)
	m0 = playDealer(h0, shoes, c)
	end = finishHands(g0, g1, shoes, next, m1, seats-1, end)
	m1 = playDealer(h1, shoes, c)
	ends[seats-1] = end
	finishDealer(g0, g0, shoes, next, m0)
	finishDealer(g0, g1, shoes, next, m1)
	m0, m1, played := settle(h1)
	sum := int64(0)
	for e := unsafe.Add(extra, 16); e != end; e = unsafe.Add(e, 16) {
		x := uintptr(*(*uint32)(e))
		g := unsafe.Add(g0, x>>8)
		score, up := int64(x<<58)>>58, int64(*(*uint8)(P(&(*Group)(g).result[dealer].score)))
		win := int64(*(*uint8)(P(&(*Group)(g).bet))) << (x >> 6 & 1) * 2
		if score == up {
			win = 0
		}
		if score < up {
			win = -win
		}
		sum += win
		*(*int64)(unsafe.Add(e, 8)) = int64(sum)
	}
	last := int64(0)
	for i := range ends {
		sum := int64(*(*int64)(unsafe.Add(ends[i], 8-16)))
		totals[i] += sum - last
		last = sum
	}
	return m0, m1, played
}

func startFour(a *arena, l *[4]uint8, seed uint32) uint32 {
	var s [4]P
	for i, lane := range l {
		n := uintptr(lane & 15)
		g := (*Group)(P(&a.groups[lane>>4&7]))
		(*H)(P(&g.pos0))[n] = uint16(uintptr(lane) * shoe)
		*at8(&g.count, n) = 0
		*at8(&g.live, n) = 255
		*at8(&g.rounds, n) = 255
		s[i] = unsafe.Add(P(&a.shoes), uintptr(lane)*shoe)
		a.seeds[lane&127] = seed + uint32(i)*(415*step&0xffffffff)
	}
	shuffleFour(s[0], s[1], s[2], s[3], P(&a.decks), P(&a.target), seed)
	return seed + 4*415*step&0xffffffff
}

func fill(a *arena, seed uint32) uint32 {
	for i := uint8(0); i < lanes; i += 4 {
		seed = startFour(a, &[4]uint8{i, i + 1, i + 2, i + 3}, seed)
	}
	return seed
}

func simulate(rounds int, seed uint32) [seats]int64 {
	a := (*arena)(P((uintptr(P(&space)) + 127) &^ 127))
	buildNext(P(&a.next))
	for i := uintptr(0); i < lanes; i++ {
		g := (*Group)(P(&a.groups[i>>4]))
		(*H)(P(&g.end0))[i&15] = uint16(i*shoe + cards)
		(*H)(P(&g.last0))[i&15] = uint16(i*shoe + cards - cut)
	}
	prime(P(&a.target), seed)
	interval := 0
	if rounds > 1000 {
		interval = rounds / 100
	}
	report, played := interval, 0
	progress := func() {
		for interval != 0 && report <= played {
			os.Stderr.WriteString("\tProgress: " + strconv.Itoa(report*100/rounds) + "%\r")
			report += interval
		}
	}
	if rounds >= 2*lanes*shoeRounds {
		var w0, w1 uint64
		seed = fill(a, seed)
		for {
			m0, m1, n := playRound(a)
			if n == 0 {
				break
			}
			played += n
			if interval != 0 && report <= played {
				progress()
			}
			if played+lanes*shoeRounds > rounds {
				continue
			}
			w0 |= m0
			w1 |= m1
			for n := bits.OnesCount64(w0) + bits.OnesCount64(w1); n >= 4; n -= 4 {
				var l [4]uint8
				for i := range l {
					w, high, r := w0, 0, w1
					if w0 == 0 {
						w, high, r = w1, 64, w1&(w1-1)
					}
					b := bits.TrailingZeros64(w)
					l[i] = uint8(high | b&3<<4 | b>>2)
					w0, w1 = w0&(w0-1), r
				}
				seed = startFour(a, &l, seed)
			}
		}
	}
	for played < rounds {
		saved, batch := totals, 0
		seed = fill(a, seed)
		for {
			_, _, n := playRound(a)
			if n == 0 {
				break
			}
			batch += n
		}
		if batch > rounds-played {
			batch = rounds - played
			totals = saved
			left := batch
			for i := uintptr(0); i < lanes; i++ {
				g := (*Group)(P(&a.groups[i>>4]))
				n := i & 15
				limit := min(255-int(*at8(&g.rounds, n)), left)
				left -= limit
				*at8(&g.rounds, n) = uint8(limit)
				*at8(&g.live, n) = 0
				if limit > 0 {
					*at8(&g.live, n) = 255
				}
				*at8(&g.count, n) = 0
				(*H)(P(&g.pos0))[n] = uint16(i * shoe)
			}
			for {
				if _, _, n := playRound(a); n == 0 {
					break
				}
			}
		}
		played += batch
		progress()
	}
	for i := range totals {
		totals[i] *= betUnit
	}
	return totals
}

var mask5, mask3 = uint64s(0x5555555555555555), uint64s(0x3333333333333333)

func uint64s(x uint64) [2]uint64 { return [2]uint64{x, x} }
