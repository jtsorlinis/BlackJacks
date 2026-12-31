import _Builtin_intrinsics.arm.neon

typealias P = UnsafeMutableRawPointer
typealias V = SIMD16<UInt8>
typealias W = SIMD4<UInt32>
typealias S = SIMD4<Int32>

@inline(__always) var HARD: Int { 240 }
@inline(__always) var SOFT: Int { 256 }
@inline(__always) var SPLITS: Int { 272 }
@inline(__always) var DOUBLES: Int { 288 }
@inline(__always) var COUNT: Int { 304 }
@inline(__always) var BETS: Int { 336 }
@inline(__always) var LIVE: Int { 352 }
@inline(__always) var ROUNDS: Int { 368 }
@inline(__always) var POS: Int { 384 }
@inline(__always) var LAST: Int { 416 }
@inline(__always) var SCORE: Int { 448 }
@inline(__always) var STAKE: Int { 464 }
@inline(__always) var TODO: Int { 640 }
@inline(__always) var TOTAL: Int { 656 }
@inline(__always) var IS_HARD: Int { 672 }
@inline(__always) var SPLIT: Int { 688 }
@inline(__always) var XNEEDED: Int { 704 }
@inline(__always) var XCOUNT: Int { 720 }
@inline(__always) var TWO: Int { 736 }

@inline(__always) var SHOES: Int { 8192 }
@inline(__always) var STATES: Int { 8192 + 57344 + 128 }
@inline(__always) var DECKS: Int { 8192 + 57344 + 128 + 20992 }
@inline(__always) var TOTALS: Int { 8192 + 57344 + 128 + 20992 + 1792 }
@inline(__always) var EXTRAS: Int { 8192 + 57344 + 128 + 20992 + 1792 + 256 + 3264 + 64 + 256 }
@inline(__always) var MEMORY: Int { 8192 + 57344 + 128 + 20992 + 1792 + 256 + 3264 + 64 + 256 + 128 * 21 * 16 + 32 }

@inline(__always) var FRESH: Int { 2048 + 3264 + 64 }
@inline(__always) var STEP: UInt32 { 0x9e3779b9 }

@inline(__always) var HARD_LIMITS: V { V(17, 17, 13, 13, 12, 12, 12, 17, 17, 17, 17, 0, 0, 0, 0, 0) }
@inline(__always) var SOFT_LIMITS: V { V(7, 9, 8, 8, 8, 8, 8, 8, 8, 9, 9, 0, 0, 0, 0, 0) }
@inline(__always) var SPLIT_RANKS: V { V(0, 160, 251, 251, 251, 255, 255, 179, 224, 224, 160, 0, 0, 0, 0, 0) }
@inline(__always) var DOUBLE_HANDS: V { V(0, 0, 6, 103, 119, 127, 127, 6, 6, 6, 4, 0, 0, 0, 0, 0) }
@inline(__always) var RANK_BITS: V { V(0, 128, 1, 2, 4, 0, 8, 16, 32, 64, 0, 0, 0, 0, 0, 0) }
@inline(__always) var HILO: V { V(0, 255, 1, 1, 1, 1, 1, 0, 0, 0, 255, 0, 0, 0, 0, 0) }
@inline(__always) var ACE11: V { V(0, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) }
@inline(__always) var LANE: V { V(0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15) }
@inline(__always) var BITS: V { V(1, 2, 4, 8, 16, 32, 64, 128, 1, 2, 4, 8, 16, 32, 64, 128) }
@inline(__always) var HAND_LOW: V { V(0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 4, 0, 0, 0, 0) }
@inline(__always) var HAND_HIGH: V { V(0, 0, 0, 0, 0, 0, 0, 0, 0, 8, 8, 16, 16, 32, 64, 0) }

@inline(__always) func n(_ x: UInt8) -> V { V(repeating: x) }
@inline(__always) func lv(_ p: P, _ o: Int) -> V { p.loadUnaligned(fromByteOffset: o, as: V.self) }
@inline(__always) func av(_ p: P, _ o: Int) -> V { p.load(fromByteOffset: o, as: V.self) }
@inline(__always) func ab(_ p: P, _ o: Int) -> SIMD16<Int8> { p.load(fromByteOffset: o, as: SIMD16<Int8>.self) }
@inline(__always) func sv(_ p: P, _ o: Int, _ v: V) { p.storeBytes(of: v, toByteOffset: o, as: V.self) }
@inline(__always) func lb(_ p: P, _ o: Int) -> UInt8 { p.load(fromByteOffset: o, as: UInt8.self) }
@inline(__always) func sb(_ p: P, _ o: Int, _ v: UInt8) { p.storeBytes(of: v, toByteOffset: o, as: UInt8.self) }
@inline(__always) func ub(_ p: P, _ o: Int) -> UInt32 { UInt32(truncatingIfNeeded: lb(p, o)) }
@inline(__always) func lh(_ p: P, _ o: Int) -> Int { Int(p.load(fromByteOffset: o, as: UInt16.self)) }
@inline(__always) func sh(_ p: P, _ o: Int, _ v: Int) { p.storeBytes(of: UInt16(truncatingIfNeeded: v), toByteOffset: o, as: UInt16.self) }
@inline(__always) func lq(_ p: P, _ o: Int) -> UInt64 { p.loadUnaligned(fromByteOffset: o, as: UInt64.self) }
@inline(__always) func sq(_ p: P, _ o: Int, _ v: UInt64) { p.storeBytes(of: v, toByteOffset: o, as: UInt64.self) }

@inline(never) func buildNextStates(_ m: P) {
  var out = m + STATES, up = 0
  while up < 11 {
    let hard = n(HARD_LIMITS[up]), soft = n(SOFT_LIMITS[up]), doubles = n(DOUBLE_HANDS[up])
    var state = 0
    while state < 96 {
      let split = state >= 80, doubled = !split && state >= 40
      let hand = split ? state - 80 : doubled ? state - 40 : state
      let held = split ? hand == 1 : hand > 20
      let total = LANE &+ n(UInt8(truncatingIfNeeded: !split && held ? hand - 20 : hand))
      let ace = (held ? n(255) : vceqq_u8(LANE, n(1))) & vcgeq_u8(n(11), total)
      let index = total &+ (ace & n(20)), value = (total &+ (ace & n(10))) & vcgeq_u8(n(21), total)
      var next = value | n(0x80)
      if state == 80 {
        next = n(0x80)
      } else if doubled {
        next = value &+ n(0xa0)
      } else if !split || hand != 1 {
        next = vbslq_u8(vcgtq_u8(vbslq_u8(ace, soft, hard), total), index, next)
        if split {
          next = vbslq_u8(vtstq_u8(vqtbl2q_u8(uint8x16x2_t(val: (HAND_LOW, HAND_HIGH)), index &+ (ace & n(2))), doubles), index &+ n(40), next)
        }
      }
      sv(out, 0, next)
      out += 16
      state += 1
    }
    up += 1
  }
}

@inline(__always) func mix(_ x: W, _ k: (W, W, W, W, W, S)) -> S {
  var r = x
  r = r ^ (r &>> 16)
  r = r &* k.0
  r = r ^ (r &>> 15)
  r = r &* k.1
  return unsafeBitCast(veor3q_u8(unsafeBitCast(r, to: V.self), unsafeBitCast(r &>> 15, to: V.self), unsafeBitCast(k.2, to: V.self)), to: S.self)
}

@inline(__always) func flip(_ r: W, _ k: W) -> S {
  return unsafeBitCast(veor3q_u8(unsafeBitCast(r, to: V.self), unsafeBitCast(r &>> 15, to: V.self), unsafeBitCast(k, to: V.self)), to: S.self)
}

@inline(__always) func target(_ at: P, _ o: Int, _ state: inout W, _ low: S, _ high: S, _ k: (W, W, W, W, W, S)) {
  let c = state &+ k.3
  let x = vqdmulhq_s32(mix(state, k), low), y = vqdmulhq_s32(mix(c, k), high)
  state = state &+ k.4
  at.storeBytes(of: vaddhn_high_s32(vaddhn_s32(x, low), y, high), toByteOffset: o, as: SIMD8<Int16>.self)
}

@inline(__always) func swap(_ deck: P, _ top: P, _ d: Int, _ p: Int, _ l: Int, _ r: UInt64, _ x: inout UInt64) {
  let t = Int(truncatingIfNeeded: l == 3 ? r &>> 48 : (r &>> UInt64(16 * l)) & 0xffff)
  let mine = lb(top, d * 448 - p)
  let theirs = UInt64(lb(deck + d * 448, t))
  sb(deck + d * 448, t, mine)
  x = p == 0 ? theirs : (x & ~(255 &<< UInt64(8 * p))) | (theirs &<< UInt64(8 * p))
}

@inline(__always) func begin(_ s: P, _ seed: UInt32) -> W {
  s.storeBytes(of: seed, toByteOffset: 432, as: UInt32.self)
  sb(s, 436, 1)
  return W(repeating: seed) &+ W(25 &* STEP, 26 &* STEP, 27 &* STEP, 28 &* STEP)
}

@inline(__always) func finishDeck(_ s: P, _ deck: P) {
  sv(s, 0, n(0))
  sv(s, 16, lv(deck, 0))
  sv(s, 32, lv(deck, 16))
}

@inline(never) func setConstants(_ deck: P) {
  var i = 0
  while i < 208 {
    let r = i % 13
    sb(deck, FRESH + i, UInt8(truncatingIfNeeded: r < 10 ? r + 1 : 10))
    i += 1
  }
  deck.storeBytes(of: (W(repeating: 0x21f0aaad), W(repeating: 0x735a2d97), W(repeating: 0x80000000), W(repeating: 4 &* STEP), W(repeating: 8 &* STEP), S(repeating: 8 << 15)), toByteOffset: 1920, as: (W, W, W, W, W, S).self)
}

@inline(never) func prime(_ deck: P, _ seed: UInt32) {
  let k = deck.load(fromByteOffset: 1920, as: (W, W, W, W, W, S).self)
  var d = 0
  while d < 4 {
    var t = W(repeating: seed &+ UInt32(truncatingIfNeeded: d * 415) &* STEP) &+ W(STEP, 2 &* STEP, 3 &* STEP, 4 &* STEP)
    var low = S(416 << 15, 415 << 15, 414 << 15, 413 << 15), high = S(412 << 15, 411 << 15, 410 << 15, 409 << 15)
    var i = 0
    while i < 3 {
      target(deck + 5120, i * 64 + d * 16, &t, low, high, k)
      low = low &- k.5
      high = high &- k.5
      i += 1
    }
    d += 1
  }
}

@inline(never) func shuffleFour(_ p0: P, _ p1: P, _ p2: P, _ p3: P, _ seed: UInt32, _ deck: P) {
  let k = deck.load(fromByteOffset: 1920, as: (W, W, W, W, W, S).self)
  var low = S(392 << 15, 391 << 15, 390 << 15, 389 << 15), high = S(388 << 15, 387 << 15, 386 << 15, 385 << 15)
  var t0 = begin(p0, seed)
  var t1 = begin(p1, seed &+ 415 &* STEP)
  var t2 = begin(p2, seed &+ 830 &* STEP)
  var t3 = begin(p3, seed &+ 1245 &* STEP)
  let f = deck.load(fromByteOffset: FRESH, as: (V, V, V, V, V, V, V, V, V, V, V, V, V).self)
  sv(deck, 0, f.0)
  sv(deck, 16, f.1)
  sv(deck, 32, f.2)
  sv(deck, 48, f.3)
  sv(deck, 64, f.4)
  sv(deck, 80, f.5)
  sv(deck, 96, f.6)
  sv(deck, 112, f.7)
  sv(deck, 128, f.8)
  sv(deck, 144, f.9)
  sv(deck, 160, f.10)
  sv(deck, 176, f.11)
  sv(deck, 192, f.12)
  sv(deck, 208, f.0)
  sv(deck, 224, f.1)
  sv(deck, 240, f.2)
  sv(deck, 256, f.3)
  sv(deck, 272, f.4)
  sv(deck, 288, f.5)
  sv(deck, 304, f.6)
  sv(deck, 320, f.7)
  sv(deck, 336, f.8)
  sv(deck, 352, f.9)
  sv(deck, 368, f.10)
  sv(deck, 384, f.11)
  sv(deck, 400, f.12)
  sv(deck, 448, f.0)
  sv(deck, 464, f.1)
  sv(deck, 480, f.2)
  sv(deck, 496, f.3)
  sv(deck, 512, f.4)
  sv(deck, 528, f.5)
  sv(deck, 544, f.6)
  sv(deck, 560, f.7)
  sv(deck, 576, f.8)
  sv(deck, 592, f.9)
  sv(deck, 608, f.10)
  sv(deck, 624, f.11)
  sv(deck, 640, f.12)
  sv(deck, 656, f.0)
  sv(deck, 672, f.1)
  sv(deck, 688, f.2)
  sv(deck, 704, f.3)
  sv(deck, 720, f.4)
  sv(deck, 736, f.5)
  sv(deck, 752, f.6)
  sv(deck, 768, f.7)
  sv(deck, 784, f.8)
  sv(deck, 800, f.9)
  sv(deck, 816, f.10)
  sv(deck, 832, f.11)
  sv(deck, 848, f.12)
  sv(deck, 896, f.0)
  sv(deck, 912, f.1)
  sv(deck, 928, f.2)
  sv(deck, 944, f.3)
  sv(deck, 960, f.4)
  sv(deck, 976, f.5)
  sv(deck, 992, f.6)
  sv(deck, 1008, f.7)
  sv(deck, 1024, f.8)
  sv(deck, 1040, f.9)
  sv(deck, 1056, f.10)
  sv(deck, 1072, f.11)
  sv(deck, 1088, f.12)
  sv(deck, 1104, f.0)
  sv(deck, 1120, f.1)
  sv(deck, 1136, f.2)
  sv(deck, 1152, f.3)
  sv(deck, 1168, f.4)
  sv(deck, 1184, f.5)
  sv(deck, 1200, f.6)
  sv(deck, 1216, f.7)
  sv(deck, 1232, f.8)
  sv(deck, 1248, f.9)
  sv(deck, 1264, f.10)
  sv(deck, 1280, f.11)
  sv(deck, 1296, f.12)
  sv(deck, 1344, f.0)
  sv(deck, 1360, f.1)
  sv(deck, 1376, f.2)
  sv(deck, 1392, f.3)
  sv(deck, 1408, f.4)
  sv(deck, 1424, f.5)
  sv(deck, 1440, f.6)
  sv(deck, 1456, f.7)
  sv(deck, 1472, f.8)
  sv(deck, 1488, f.9)
  sv(deck, 1504, f.10)
  sv(deck, 1520, f.11)
  sv(deck, 1536, f.12)
  sv(deck, 1552, f.0)
  sv(deck, 1568, f.1)
  sv(deck, 1584, f.2)
  sv(deck, 1600, f.3)
  sv(deck, 1616, f.4)
  sv(deck, 1632, f.5)
  sv(deck, 1648, f.6)
  sv(deck, 1664, f.7)
  sv(deck, 1680, f.8)
  sv(deck, 1696, f.9)
  sv(deck, 1712, f.10)
  sv(deck, 1728, f.11)
  sv(deck, 1744, f.12)
  var top = deck + 415, at = deck + 2048
  sv(at, 0, lv(at, 3072))
  sv(at, 16, lv(at, 3088))
  sv(at, 32, lv(at, 3104))
  sv(at, 48, lv(at, 3120))
  sv(at, 64, lv(at, 3136))
  sv(at, 80, lv(at, 3152))
  sv(at, 96, lv(at, 3168))
  sv(at, 112, lv(at, 3184))
  sv(at, 128, lv(at, 3200))
  sv(at, 144, lv(at, 3216))
  sv(at, 160, lv(at, 3232))
  sv(at, 176, lv(at, 3248))
  var x0: UInt64 = 0, x1: UInt64 = 0, x2: UInt64 = 0, x3: UInt64 = 0
  var out = 0
  let stop = deck + 4928
  repeat {
    do {
      let r00 = lq(at, 0)
      let r01 = lq(at, 8)
      let r10 = lq(at, 16)
      let r11 = lq(at, 24)
      let r20 = lq(at, 32)
      let r21 = lq(at, 40)
      let r30 = lq(at, 48)
      let r31 = lq(at, 56)
      let c0 = t0 &+ k.3
      let pa0 = t0 ^ (t0 &>> 16)
      let qa0 = c0 ^ (c0 &>> 16)
      let pb0 = pa0 &* k.0
      let qb0 = qa0 &* k.0
      let pc0 = pb0 ^ (pb0 &>> 15)
      let qc0 = qb0 ^ (qb0 &>> 15)
      let pd0 = pc0 &* k.1
      let qd0 = qc0 &* k.1
      let pe0 = flip(pd0, k.2)
      swap(deck, top, 0, 0, 0, r00, &x0)
      let qe0 = flip(qd0, k.2)
      let pf0 = vqdmulhq_s32(pe0, low)
      swap(deck, top, 1, 0, 0, r10, &x1)
      let qf0 = vqdmulhq_s32(qe0, high)
      t0 = c0 &+ k.3
      swap(deck, top, 2, 0, 0, r20, &x2)
      let n0 = vaddhn_high_s32(vaddhn_s32(pf0, low), qf0, high)
      let c1 = t1 &+ k.3
      swap(deck, top, 3, 0, 0, r30, &x3)
      let pa1 = t1 ^ (t1 &>> 16)
      swap(deck, top, 0, 1, 1, r00, &x0)
      let qa1 = c1 ^ (c1 &>> 16)
      let pb1 = pa1 &* k.0
      swap(deck, top, 1, 1, 1, r10, &x1)
      let qb1 = qa1 &* k.0
      let pc1 = pb1 ^ (pb1 &>> 15)
      swap(deck, top, 2, 1, 1, r20, &x2)
      let qc1 = qb1 ^ (qb1 &>> 15)
      let pd1 = pc1 &* k.1
      swap(deck, top, 3, 1, 1, r30, &x3)
      let qd1 = qc1 &* k.1
      let pe1 = flip(pd1, k.2)
      swap(deck, top, 0, 2, 2, r00, &x0)
      let qe1 = flip(qd1, k.2)
      let pf1 = vqdmulhq_s32(pe1, low)
      swap(deck, top, 1, 2, 2, r10, &x1)
      let qf1 = vqdmulhq_s32(qe1, high)
      t1 = c1 &+ k.3
      swap(deck, top, 2, 2, 2, r20, &x2)
      let n1 = vaddhn_high_s32(vaddhn_s32(pf1, low), qf1, high)
      swap(deck, top, 3, 2, 2, r30, &x3)
      at.storeBytes(of: n0, toByteOffset: 192, as: SIMD8<Int16>.self)
      at.storeBytes(of: n1, toByteOffset: 208, as: SIMD8<Int16>.self)
      swap(deck, top, 0, 3, 3, r00, &x0)
      let c2 = t2 &+ k.3
      let pa2 = t2 ^ (t2 &>> 16)
      swap(deck, top, 1, 3, 3, r10, &x1)
      let qa2 = c2 ^ (c2 &>> 16)
      let pb2 = pa2 &* k.0
      swap(deck, top, 2, 3, 3, r20, &x2)
      let qb2 = qa2 &* k.0
      let pc2 = pb2 ^ (pb2 &>> 15)
      swap(deck, top, 3, 3, 3, r30, &x3)
      let qc2 = qb2 ^ (qb2 &>> 15)
      let pd2 = pc2 &* k.1
      swap(deck, top, 0, 4, 0, r01, &x0)
      let qd2 = qc2 &* k.1
      let pe2 = flip(pd2, k.2)
      swap(deck, top, 1, 4, 0, r11, &x1)
      let qe2 = flip(qd2, k.2)
      let pf2 = vqdmulhq_s32(pe2, low)
      swap(deck, top, 2, 4, 0, r21, &x2)
      let qf2 = vqdmulhq_s32(qe2, high)
      swap(deck, top, 3, 4, 0, r31, &x3)
      t2 = c2 &+ k.3
      let n2 = vaddhn_high_s32(vaddhn_s32(pf2, low), qf2, high)
      swap(deck, top, 0, 5, 1, r01, &x0)
      let c3 = t3 &+ k.3
      let pa3 = t3 ^ (t3 &>> 16)
      swap(deck, top, 1, 5, 1, r11, &x1)
      let qa3 = c3 ^ (c3 &>> 16)
      let pb3 = pa3 &* k.0
      swap(deck, top, 2, 5, 1, r21, &x2)
      let qb3 = qa3 &* k.0
      let pc3 = pb3 ^ (pb3 &>> 15)
      swap(deck, top, 3, 5, 1, r31, &x3)
      let qc3 = qb3 ^ (qb3 &>> 15)
      let pd3 = pc3 &* k.1
      swap(deck, top, 0, 6, 2, r01, &x0)
      let qd3 = qc3 &* k.1
      let pe3 = flip(pd3, k.2)
      swap(deck, top, 1, 6, 2, r11, &x1)
      let qe3 = flip(qd3, k.2)
      swap(deck, top, 2, 6, 2, r21, &x2)
      let pf3 = vqdmulhq_s32(pe3, low)
      let qf3 = vqdmulhq_s32(qe3, high)
      swap(deck, top, 3, 6, 2, r31, &x3)
      t3 = c3 &+ k.3
      let n3 = vaddhn_high_s32(vaddhn_s32(pf3, low), qf3, high)
      swap(deck, top, 0, 7, 3, r01, &x0)
      at.storeBytes(of: n2, toByteOffset: 224, as: SIMD8<Int16>.self)
      at.storeBytes(of: n3, toByteOffset: 240, as: SIMD8<Int16>.self)
      swap(deck, top, 1, 7, 3, r11, &x1)
      swap(deck, top, 2, 7, 3, r21, &x2)
      swap(deck, top, 3, 7, 3, r31, &x3)
      low = low &- k.5
      high = high &- k.5
      sq(p0, out, x0)
      sq(p1, out, x1)
      sq(p2, out, x2)
      sq(p3, out, x3)
      out += 8
      top -= 8
      at += 64
    }
    do {
      let r00 = lq(at, 0)
      let r01 = lq(at, 8)
      let r10 = lq(at, 16)
      let r11 = lq(at, 24)
      let r20 = lq(at, 32)
      let r21 = lq(at, 40)
      let r30 = lq(at, 48)
      let r31 = lq(at, 56)
      let c0 = t0 &+ k.3
      let pa0 = t0 ^ (t0 &>> 16)
      let qa0 = c0 ^ (c0 &>> 16)
      let pb0 = pa0 &* k.0
      let qb0 = qa0 &* k.0
      let pc0 = pb0 ^ (pb0 &>> 15)
      let qc0 = qb0 ^ (qb0 &>> 15)
      let pd0 = pc0 &* k.1
      let qd0 = qc0 &* k.1
      let pe0 = flip(pd0, k.2)
      swap(deck, top, 0, 0, 0, r00, &x0)
      let qe0 = flip(qd0, k.2)
      let pf0 = vqdmulhq_s32(pe0, low)
      swap(deck, top, 1, 0, 0, r10, &x1)
      let qf0 = vqdmulhq_s32(qe0, high)
      t0 = c0 &+ k.3
      swap(deck, top, 2, 0, 0, r20, &x2)
      let n0 = vaddhn_high_s32(vaddhn_s32(pf0, low), qf0, high)
      let c1 = t1 &+ k.3
      swap(deck, top, 3, 0, 0, r30, &x3)
      let pa1 = t1 ^ (t1 &>> 16)
      swap(deck, top, 0, 1, 1, r00, &x0)
      let qa1 = c1 ^ (c1 &>> 16)
      let pb1 = pa1 &* k.0
      swap(deck, top, 1, 1, 1, r10, &x1)
      let qb1 = qa1 &* k.0
      let pc1 = pb1 ^ (pb1 &>> 15)
      swap(deck, top, 2, 1, 1, r20, &x2)
      let qc1 = qb1 ^ (qb1 &>> 15)
      let pd1 = pc1 &* k.1
      swap(deck, top, 3, 1, 1, r30, &x3)
      let qd1 = qc1 &* k.1
      let pe1 = flip(pd1, k.2)
      swap(deck, top, 0, 2, 2, r00, &x0)
      let qe1 = flip(qd1, k.2)
      let pf1 = vqdmulhq_s32(pe1, low)
      swap(deck, top, 1, 2, 2, r10, &x1)
      let qf1 = vqdmulhq_s32(qe1, high)
      t1 = c1 &+ k.3
      swap(deck, top, 2, 2, 2, r20, &x2)
      let n1 = vaddhn_high_s32(vaddhn_s32(pf1, low), qf1, high)
      swap(deck, top, 3, 2, 2, r30, &x3)
      at.storeBytes(of: n0, toByteOffset: 192, as: SIMD8<Int16>.self)
      at.storeBytes(of: n1, toByteOffset: 208, as: SIMD8<Int16>.self)
      swap(deck, top, 0, 3, 3, r00, &x0)
      let c2 = t2 &+ k.3
      let pa2 = t2 ^ (t2 &>> 16)
      swap(deck, top, 1, 3, 3, r10, &x1)
      let qa2 = c2 ^ (c2 &>> 16)
      let pb2 = pa2 &* k.0
      swap(deck, top, 2, 3, 3, r20, &x2)
      let qb2 = qa2 &* k.0
      let pc2 = pb2 ^ (pb2 &>> 15)
      swap(deck, top, 3, 3, 3, r30, &x3)
      let qc2 = qb2 ^ (qb2 &>> 15)
      let pd2 = pc2 &* k.1
      swap(deck, top, 0, 4, 0, r01, &x0)
      let qd2 = qc2 &* k.1
      let pe2 = flip(pd2, k.2)
      swap(deck, top, 1, 4, 0, r11, &x1)
      let qe2 = flip(qd2, k.2)
      let pf2 = vqdmulhq_s32(pe2, low)
      swap(deck, top, 2, 4, 0, r21, &x2)
      let qf2 = vqdmulhq_s32(qe2, high)
      swap(deck, top, 3, 4, 0, r31, &x3)
      t2 = c2 &+ k.3
      let n2 = vaddhn_high_s32(vaddhn_s32(pf2, low), qf2, high)
      swap(deck, top, 0, 5, 1, r01, &x0)
      let c3 = t3 &+ k.3
      let pa3 = t3 ^ (t3 &>> 16)
      swap(deck, top, 1, 5, 1, r11, &x1)
      let qa3 = c3 ^ (c3 &>> 16)
      let pb3 = pa3 &* k.0
      swap(deck, top, 2, 5, 1, r21, &x2)
      let qb3 = qa3 &* k.0
      let pc3 = pb3 ^ (pb3 &>> 15)
      swap(deck, top, 3, 5, 1, r31, &x3)
      let qc3 = qb3 ^ (qb3 &>> 15)
      let pd3 = pc3 &* k.1
      swap(deck, top, 0, 6, 2, r01, &x0)
      let qd3 = qc3 &* k.1
      let pe3 = flip(pd3, k.2)
      swap(deck, top, 1, 6, 2, r11, &x1)
      let qe3 = flip(qd3, k.2)
      swap(deck, top, 2, 6, 2, r21, &x2)
      let pf3 = vqdmulhq_s32(pe3, low)
      let qf3 = vqdmulhq_s32(qe3, high)
      swap(deck, top, 3, 6, 2, r31, &x3)
      t3 = c3 &+ k.3
      let n3 = vaddhn_high_s32(vaddhn_s32(pf3, low), qf3, high)
      swap(deck, top, 0, 7, 3, r01, &x0)
      at.storeBytes(of: n2, toByteOffset: 224, as: SIMD8<Int16>.self)
      at.storeBytes(of: n3, toByteOffset: 240, as: SIMD8<Int16>.self)
      swap(deck, top, 1, 7, 3, r11, &x1)
      swap(deck, top, 2, 7, 3, r21, &x2)
      swap(deck, top, 3, 7, 3, r31, &x3)
      low = low &- k.5
      high = high &- k.5
      sq(p0, out, x0)
      sq(p1, out, x1)
      sq(p2, out, x2)
      sq(p3, out, x3)
      out += 8
      top -= 8
      at += 64
    }
    do {
      let r00 = lq(at, 0)
      let r01 = lq(at, 8)
      let r10 = lq(at, 16)
      let r11 = lq(at, 24)
      let r20 = lq(at, 32)
      let r21 = lq(at, 40)
      let r30 = lq(at, 48)
      let r31 = lq(at, 56)
      let c0 = t0 &+ k.3
      let pa0 = t0 ^ (t0 &>> 16)
      let qa0 = c0 ^ (c0 &>> 16)
      let pb0 = pa0 &* k.0
      let qb0 = qa0 &* k.0
      let pc0 = pb0 ^ (pb0 &>> 15)
      let qc0 = qb0 ^ (qb0 &>> 15)
      let pd0 = pc0 &* k.1
      let qd0 = qc0 &* k.1
      let pe0 = flip(pd0, k.2)
      swap(deck, top, 0, 0, 0, r00, &x0)
      let qe0 = flip(qd0, k.2)
      let pf0 = vqdmulhq_s32(pe0, low)
      swap(deck, top, 1, 0, 0, r10, &x1)
      let qf0 = vqdmulhq_s32(qe0, high)
      t0 = c0 &+ k.3
      swap(deck, top, 2, 0, 0, r20, &x2)
      let n0 = vaddhn_high_s32(vaddhn_s32(pf0, low), qf0, high)
      let c1 = t1 &+ k.3
      swap(deck, top, 3, 0, 0, r30, &x3)
      let pa1 = t1 ^ (t1 &>> 16)
      swap(deck, top, 0, 1, 1, r00, &x0)
      let qa1 = c1 ^ (c1 &>> 16)
      let pb1 = pa1 &* k.0
      swap(deck, top, 1, 1, 1, r10, &x1)
      let qb1 = qa1 &* k.0
      let pc1 = pb1 ^ (pb1 &>> 15)
      swap(deck, top, 2, 1, 1, r20, &x2)
      let qc1 = qb1 ^ (qb1 &>> 15)
      let pd1 = pc1 &* k.1
      swap(deck, top, 3, 1, 1, r30, &x3)
      let qd1 = qc1 &* k.1
      let pe1 = flip(pd1, k.2)
      swap(deck, top, 0, 2, 2, r00, &x0)
      let qe1 = flip(qd1, k.2)
      let pf1 = vqdmulhq_s32(pe1, low)
      swap(deck, top, 1, 2, 2, r10, &x1)
      let qf1 = vqdmulhq_s32(qe1, high)
      t1 = c1 &+ k.3
      swap(deck, top, 2, 2, 2, r20, &x2)
      let n1 = vaddhn_high_s32(vaddhn_s32(pf1, low), qf1, high)
      swap(deck, top, 3, 2, 2, r30, &x3)
      at.storeBytes(of: n0, toByteOffset: 192, as: SIMD8<Int16>.self)
      at.storeBytes(of: n1, toByteOffset: 208, as: SIMD8<Int16>.self)
      swap(deck, top, 0, 3, 3, r00, &x0)
      let c2 = t2 &+ k.3
      let pa2 = t2 ^ (t2 &>> 16)
      swap(deck, top, 1, 3, 3, r10, &x1)
      let qa2 = c2 ^ (c2 &>> 16)
      let pb2 = pa2 &* k.0
      swap(deck, top, 2, 3, 3, r20, &x2)
      let qb2 = qa2 &* k.0
      let pc2 = pb2 ^ (pb2 &>> 15)
      swap(deck, top, 3, 3, 3, r30, &x3)
      let qc2 = qb2 ^ (qb2 &>> 15)
      let pd2 = pc2 &* k.1
      swap(deck, top, 0, 4, 0, r01, &x0)
      let qd2 = qc2 &* k.1
      let pe2 = flip(pd2, k.2)
      swap(deck, top, 1, 4, 0, r11, &x1)
      let qe2 = flip(qd2, k.2)
      let pf2 = vqdmulhq_s32(pe2, low)
      swap(deck, top, 2, 4, 0, r21, &x2)
      let qf2 = vqdmulhq_s32(qe2, high)
      swap(deck, top, 3, 4, 0, r31, &x3)
      t2 = c2 &+ k.3
      let n2 = vaddhn_high_s32(vaddhn_s32(pf2, low), qf2, high)
      swap(deck, top, 0, 5, 1, r01, &x0)
      let c3 = t3 &+ k.3
      let pa3 = t3 ^ (t3 &>> 16)
      swap(deck, top, 1, 5, 1, r11, &x1)
      let qa3 = c3 ^ (c3 &>> 16)
      let pb3 = pa3 &* k.0
      swap(deck, top, 2, 5, 1, r21, &x2)
      let qb3 = qa3 &* k.0
      let pc3 = pb3 ^ (pb3 &>> 15)
      swap(deck, top, 3, 5, 1, r31, &x3)
      let qc3 = qb3 ^ (qb3 &>> 15)
      let pd3 = pc3 &* k.1
      swap(deck, top, 0, 6, 2, r01, &x0)
      let qd3 = qc3 &* k.1
      let pe3 = flip(pd3, k.2)
      swap(deck, top, 1, 6, 2, r11, &x1)
      let qe3 = flip(qd3, k.2)
      swap(deck, top, 2, 6, 2, r21, &x2)
      let pf3 = vqdmulhq_s32(pe3, low)
      let qf3 = vqdmulhq_s32(qe3, high)
      swap(deck, top, 3, 6, 2, r31, &x3)
      t3 = c3 &+ k.3
      let n3 = vaddhn_high_s32(vaddhn_s32(pf3, low), qf3, high)
      swap(deck, top, 0, 7, 3, r01, &x0)
      at.storeBytes(of: n2, toByteOffset: 224, as: SIMD8<Int16>.self)
      at.storeBytes(of: n3, toByteOffset: 240, as: SIMD8<Int16>.self)
      swap(deck, top, 1, 7, 3, r11, &x1)
      swap(deck, top, 2, 7, 3, r21, &x2)
      swap(deck, top, 3, 7, 3, r31, &x3)
      low = low &- k.5
      high = high &- k.5
      sq(p0, out, x0)
      sq(p1, out, x1)
      sq(p2, out, x2)
      sq(p3, out, x3)
      out += 8
      top -= 8
      at += 64
    }
  } while at != stop
  let jump = W(repeating: 1276 &* STEP)
  t0 = t0 &+ jump
  t1 = t1 &+ jump
  t2 = t2 &+ jump
  t3 = t3 &+ jump
  low = S(416 << 15, 415 << 15, 414 << 15, 413 << 15)
  high = S(412 << 15, 411 << 15, 410 << 15, 409 << 15)
  do {
    let r00 = lq(at, 0)
    let r01 = lq(at, 8)
    let r10 = lq(at, 16)
    let r11 = lq(at, 24)
    let r20 = lq(at, 32)
    let r21 = lq(at, 40)
    let r30 = lq(at, 48)
    let r31 = lq(at, 56)
    let c0 = t0 &+ k.3
    let pa0 = t0 ^ (t0 &>> 16)
    let qa0 = c0 ^ (c0 &>> 16)
    let pb0 = pa0 &* k.0
    let qb0 = qa0 &* k.0
    let pc0 = pb0 ^ (pb0 &>> 15)
    let qc0 = qb0 ^ (qb0 &>> 15)
    let pd0 = pc0 &* k.1
    let qd0 = qc0 &* k.1
    let pe0 = flip(pd0, k.2)
    swap(deck, top, 0, 0, 0, r00, &x0)
    let qe0 = flip(qd0, k.2)
    let pf0 = vqdmulhq_s32(pe0, low)
    swap(deck, top, 1, 0, 0, r10, &x1)
    let qf0 = vqdmulhq_s32(qe0, high)
    t0 = c0 &+ k.3
    swap(deck, top, 2, 0, 0, r20, &x2)
    let n0 = vaddhn_high_s32(vaddhn_s32(pf0, low), qf0, high)
    let c1 = t1 &+ k.3
    swap(deck, top, 3, 0, 0, r30, &x3)
    let pa1 = t1 ^ (t1 &>> 16)
    swap(deck, top, 0, 1, 1, r00, &x0)
    let qa1 = c1 ^ (c1 &>> 16)
    let pb1 = pa1 &* k.0
    swap(deck, top, 1, 1, 1, r10, &x1)
    let qb1 = qa1 &* k.0
    let pc1 = pb1 ^ (pb1 &>> 15)
    swap(deck, top, 2, 1, 1, r20, &x2)
    let qc1 = qb1 ^ (qb1 &>> 15)
    let pd1 = pc1 &* k.1
    swap(deck, top, 3, 1, 1, r30, &x3)
    let qd1 = qc1 &* k.1
    let pe1 = flip(pd1, k.2)
    swap(deck, top, 0, 2, 2, r00, &x0)
    let qe1 = flip(qd1, k.2)
    let pf1 = vqdmulhq_s32(pe1, low)
    swap(deck, top, 1, 2, 2, r10, &x1)
    let qf1 = vqdmulhq_s32(qe1, high)
    t1 = c1 &+ k.3
    swap(deck, top, 2, 2, 2, r20, &x2)
    let n1 = vaddhn_high_s32(vaddhn_s32(pf1, low), qf1, high)
    swap(deck, top, 3, 2, 2, r30, &x3)
    at.storeBytes(of: n0, toByteOffset: 192, as: SIMD8<Int16>.self)
    at.storeBytes(of: n1, toByteOffset: 208, as: SIMD8<Int16>.self)
    swap(deck, top, 0, 3, 3, r00, &x0)
    let c2 = t2 &+ k.3
    let pa2 = t2 ^ (t2 &>> 16)
    swap(deck, top, 1, 3, 3, r10, &x1)
    let qa2 = c2 ^ (c2 &>> 16)
    let pb2 = pa2 &* k.0
    swap(deck, top, 2, 3, 3, r20, &x2)
    let qb2 = qa2 &* k.0
    let pc2 = pb2 ^ (pb2 &>> 15)
    swap(deck, top, 3, 3, 3, r30, &x3)
    let qc2 = qb2 ^ (qb2 &>> 15)
    let pd2 = pc2 &* k.1
    swap(deck, top, 0, 4, 0, r01, &x0)
    let qd2 = qc2 &* k.1
    let pe2 = flip(pd2, k.2)
    swap(deck, top, 1, 4, 0, r11, &x1)
    let qe2 = flip(qd2, k.2)
    let pf2 = vqdmulhq_s32(pe2, low)
    swap(deck, top, 2, 4, 0, r21, &x2)
    let qf2 = vqdmulhq_s32(qe2, high)
    swap(deck, top, 3, 4, 0, r31, &x3)
    t2 = c2 &+ k.3
    let n2 = vaddhn_high_s32(vaddhn_s32(pf2, low), qf2, high)
    swap(deck, top, 0, 5, 1, r01, &x0)
    let c3 = t3 &+ k.3
    let pa3 = t3 ^ (t3 &>> 16)
    swap(deck, top, 1, 5, 1, r11, &x1)
    let qa3 = c3 ^ (c3 &>> 16)
    let pb3 = pa3 &* k.0
    swap(deck, top, 2, 5, 1, r21, &x2)
    let qb3 = qa3 &* k.0
    let pc3 = pb3 ^ (pb3 &>> 15)
    swap(deck, top, 3, 5, 1, r31, &x3)
    let qc3 = qb3 ^ (qb3 &>> 15)
    let pd3 = pc3 &* k.1
    swap(deck, top, 0, 6, 2, r01, &x0)
    let qd3 = qc3 &* k.1
    let pe3 = flip(pd3, k.2)
    swap(deck, top, 1, 6, 2, r11, &x1)
    let qe3 = flip(qd3, k.2)
    swap(deck, top, 2, 6, 2, r21, &x2)
    let pf3 = vqdmulhq_s32(pe3, low)
    let qf3 = vqdmulhq_s32(qe3, high)
    swap(deck, top, 3, 6, 2, r31, &x3)
    t3 = c3 &+ k.3
    let n3 = vaddhn_high_s32(vaddhn_s32(pf3, low), qf3, high)
    swap(deck, top, 0, 7, 3, r01, &x0)
    at.storeBytes(of: n2, toByteOffset: 224, as: SIMD8<Int16>.self)
    at.storeBytes(of: n3, toByteOffset: 240, as: SIMD8<Int16>.self)
    swap(deck, top, 1, 7, 3, r11, &x1)
    swap(deck, top, 2, 7, 3, r21, &x2)
    swap(deck, top, 3, 7, 3, r31, &x3)
    low = low &- k.5
    high = high &- k.5
    sq(p0, out, x0)
    sq(p1, out, x1)
    sq(p2, out, x2)
    sq(p3, out, x3)
    out += 8
    top -= 8
    at += 64
  }
  do {
    let r00 = lq(at, 0)
    let r01 = lq(at, 8)
    let r10 = lq(at, 16)
    let r11 = lq(at, 24)
    let r20 = lq(at, 32)
    let r21 = lq(at, 40)
    let r30 = lq(at, 48)
    let r31 = lq(at, 56)
    let c0 = t0 &+ k.3
    let pa0 = t0 ^ (t0 &>> 16)
    let qa0 = c0 ^ (c0 &>> 16)
    let pb0 = pa0 &* k.0
    let qb0 = qa0 &* k.0
    let pc0 = pb0 ^ (pb0 &>> 15)
    let qc0 = qb0 ^ (qb0 &>> 15)
    let pd0 = pc0 &* k.1
    let qd0 = qc0 &* k.1
    let pe0 = flip(pd0, k.2)
    swap(deck, top, 0, 0, 0, r00, &x0)
    let qe0 = flip(qd0, k.2)
    let pf0 = vqdmulhq_s32(pe0, low)
    swap(deck, top, 1, 0, 0, r10, &x1)
    let qf0 = vqdmulhq_s32(qe0, high)
    t0 = c0 &+ k.3
    swap(deck, top, 2, 0, 0, r20, &x2)
    let n0 = vaddhn_high_s32(vaddhn_s32(pf0, low), qf0, high)
    let c1 = t1 &+ k.3
    swap(deck, top, 3, 0, 0, r30, &x3)
    let pa1 = t1 ^ (t1 &>> 16)
    swap(deck, top, 0, 1, 1, r00, &x0)
    let qa1 = c1 ^ (c1 &>> 16)
    let pb1 = pa1 &* k.0
    swap(deck, top, 1, 1, 1, r10, &x1)
    let qb1 = qa1 &* k.0
    let pc1 = pb1 ^ (pb1 &>> 15)
    swap(deck, top, 2, 1, 1, r20, &x2)
    let qc1 = qb1 ^ (qb1 &>> 15)
    let pd1 = pc1 &* k.1
    swap(deck, top, 3, 1, 1, r30, &x3)
    let qd1 = qc1 &* k.1
    let pe1 = flip(pd1, k.2)
    swap(deck, top, 0, 2, 2, r00, &x0)
    let qe1 = flip(qd1, k.2)
    let pf1 = vqdmulhq_s32(pe1, low)
    swap(deck, top, 1, 2, 2, r10, &x1)
    let qf1 = vqdmulhq_s32(qe1, high)
    t1 = c1 &+ k.3
    swap(deck, top, 2, 2, 2, r20, &x2)
    let n1 = vaddhn_high_s32(vaddhn_s32(pf1, low), qf1, high)
    swap(deck, top, 3, 2, 2, r30, &x3)
    at.storeBytes(of: n0, toByteOffset: 192, as: SIMD8<Int16>.self)
    at.storeBytes(of: n1, toByteOffset: 208, as: SIMD8<Int16>.self)
    swap(deck, top, 0, 3, 3, r00, &x0)
    let c2 = t2 &+ k.3
    let pa2 = t2 ^ (t2 &>> 16)
    swap(deck, top, 1, 3, 3, r10, &x1)
    let qa2 = c2 ^ (c2 &>> 16)
    let pb2 = pa2 &* k.0
    swap(deck, top, 2, 3, 3, r20, &x2)
    let qb2 = qa2 &* k.0
    let pc2 = pb2 ^ (pb2 &>> 15)
    swap(deck, top, 3, 3, 3, r30, &x3)
    let qc2 = qb2 ^ (qb2 &>> 15)
    let pd2 = pc2 &* k.1
    swap(deck, top, 0, 4, 0, r01, &x0)
    let qd2 = qc2 &* k.1
    let pe2 = flip(pd2, k.2)
    swap(deck, top, 1, 4, 0, r11, &x1)
    let qe2 = flip(qd2, k.2)
    let pf2 = vqdmulhq_s32(pe2, low)
    swap(deck, top, 2, 4, 0, r21, &x2)
    let qf2 = vqdmulhq_s32(qe2, high)
    swap(deck, top, 3, 4, 0, r31, &x3)
    t2 = c2 &+ k.3
    let n2 = vaddhn_high_s32(vaddhn_s32(pf2, low), qf2, high)
    swap(deck, top, 0, 5, 1, r01, &x0)
    let c3 = t3 &+ k.3
    let pa3 = t3 ^ (t3 &>> 16)
    swap(deck, top, 1, 5, 1, r11, &x1)
    let qa3 = c3 ^ (c3 &>> 16)
    let pb3 = pa3 &* k.0
    swap(deck, top, 2, 5, 1, r21, &x2)
    let qb3 = qa3 &* k.0
    let pc3 = pb3 ^ (pb3 &>> 15)
    swap(deck, top, 3, 5, 1, r31, &x3)
    let qc3 = qb3 ^ (qb3 &>> 15)
    let pd3 = pc3 &* k.1
    swap(deck, top, 0, 6, 2, r01, &x0)
    let qd3 = qc3 &* k.1
    let pe3 = flip(pd3, k.2)
    swap(deck, top, 1, 6, 2, r11, &x1)
    let qe3 = flip(qd3, k.2)
    swap(deck, top, 2, 6, 2, r21, &x2)
    let pf3 = vqdmulhq_s32(pe3, low)
    let qf3 = vqdmulhq_s32(qe3, high)
    swap(deck, top, 3, 6, 2, r31, &x3)
    t3 = c3 &+ k.3
    let n3 = vaddhn_high_s32(vaddhn_s32(pf3, low), qf3, high)
    swap(deck, top, 0, 7, 3, r01, &x0)
    at.storeBytes(of: n2, toByteOffset: 224, as: SIMD8<Int16>.self)
    at.storeBytes(of: n3, toByteOffset: 240, as: SIMD8<Int16>.self)
    swap(deck, top, 1, 7, 3, r11, &x1)
    swap(deck, top, 2, 7, 3, r21, &x2)
    swap(deck, top, 3, 7, 3, r31, &x3)
    low = low &- k.5
    high = high &- k.5
    sq(p0, out, x0)
    sq(p1, out, x1)
    sq(p2, out, x2)
    sq(p3, out, x3)
    out += 8
    top -= 8
    at += 64
  }
  do {
    let r00 = lq(at, 0)
    let r01 = lq(at, 8)
    let r10 = lq(at, 16)
    let r11 = lq(at, 24)
    let r20 = lq(at, 32)
    let r21 = lq(at, 40)
    let r30 = lq(at, 48)
    let r31 = lq(at, 56)
    let c0 = t0 &+ k.3
    let pa0 = t0 ^ (t0 &>> 16)
    let qa0 = c0 ^ (c0 &>> 16)
    let pb0 = pa0 &* k.0
    let qb0 = qa0 &* k.0
    let pc0 = pb0 ^ (pb0 &>> 15)
    let qc0 = qb0 ^ (qb0 &>> 15)
    let pd0 = pc0 &* k.1
    let qd0 = qc0 &* k.1
    let pe0 = flip(pd0, k.2)
    swap(deck, top, 0, 0, 0, r00, &x0)
    let qe0 = flip(qd0, k.2)
    let pf0 = vqdmulhq_s32(pe0, low)
    swap(deck, top, 1, 0, 0, r10, &x1)
    let qf0 = vqdmulhq_s32(qe0, high)
    t0 = c0 &+ k.3
    swap(deck, top, 2, 0, 0, r20, &x2)
    let n0 = vaddhn_high_s32(vaddhn_s32(pf0, low), qf0, high)
    let c1 = t1 &+ k.3
    swap(deck, top, 3, 0, 0, r30, &x3)
    let pa1 = t1 ^ (t1 &>> 16)
    swap(deck, top, 0, 1, 1, r00, &x0)
    let qa1 = c1 ^ (c1 &>> 16)
    let pb1 = pa1 &* k.0
    swap(deck, top, 1, 1, 1, r10, &x1)
    let qb1 = qa1 &* k.0
    let pc1 = pb1 ^ (pb1 &>> 15)
    swap(deck, top, 2, 1, 1, r20, &x2)
    let qc1 = qb1 ^ (qb1 &>> 15)
    let pd1 = pc1 &* k.1
    swap(deck, top, 3, 1, 1, r30, &x3)
    let qd1 = qc1 &* k.1
    let pe1 = flip(pd1, k.2)
    swap(deck, top, 0, 2, 2, r00, &x0)
    let qe1 = flip(qd1, k.2)
    let pf1 = vqdmulhq_s32(pe1, low)
    swap(deck, top, 1, 2, 2, r10, &x1)
    let qf1 = vqdmulhq_s32(qe1, high)
    t1 = c1 &+ k.3
    swap(deck, top, 2, 2, 2, r20, &x2)
    let n1 = vaddhn_high_s32(vaddhn_s32(pf1, low), qf1, high)
    swap(deck, top, 3, 2, 2, r30, &x3)
    at.storeBytes(of: n0, toByteOffset: 192, as: SIMD8<Int16>.self)
    at.storeBytes(of: n1, toByteOffset: 208, as: SIMD8<Int16>.self)
    swap(deck, top, 0, 3, 3, r00, &x0)
    let c2 = t2 &+ k.3
    let pa2 = t2 ^ (t2 &>> 16)
    swap(deck, top, 1, 3, 3, r10, &x1)
    let qa2 = c2 ^ (c2 &>> 16)
    let pb2 = pa2 &* k.0
    swap(deck, top, 2, 3, 3, r20, &x2)
    let qb2 = qa2 &* k.0
    let pc2 = pb2 ^ (pb2 &>> 15)
    swap(deck, top, 3, 3, 3, r30, &x3)
    let qc2 = qb2 ^ (qb2 &>> 15)
    let pd2 = pc2 &* k.1
    swap(deck, top, 0, 4, 0, r01, &x0)
    let qd2 = qc2 &* k.1
    let pe2 = flip(pd2, k.2)
    swap(deck, top, 1, 4, 0, r11, &x1)
    let qe2 = flip(qd2, k.2)
    let pf2 = vqdmulhq_s32(pe2, low)
    swap(deck, top, 2, 4, 0, r21, &x2)
    let qf2 = vqdmulhq_s32(qe2, high)
    swap(deck, top, 3, 4, 0, r31, &x3)
    t2 = c2 &+ k.3
    let n2 = vaddhn_high_s32(vaddhn_s32(pf2, low), qf2, high)
    swap(deck, top, 0, 5, 1, r01, &x0)
    let c3 = t3 &+ k.3
    let pa3 = t3 ^ (t3 &>> 16)
    swap(deck, top, 1, 5, 1, r11, &x1)
    let qa3 = c3 ^ (c3 &>> 16)
    let pb3 = pa3 &* k.0
    swap(deck, top, 2, 5, 1, r21, &x2)
    let qb3 = qa3 &* k.0
    let pc3 = pb3 ^ (pb3 &>> 15)
    swap(deck, top, 3, 5, 1, r31, &x3)
    let qc3 = qb3 ^ (qb3 &>> 15)
    let pd3 = pc3 &* k.1
    swap(deck, top, 0, 6, 2, r01, &x0)
    let qd3 = qc3 &* k.1
    let pe3 = flip(pd3, k.2)
    swap(deck, top, 1, 6, 2, r11, &x1)
    let qe3 = flip(qd3, k.2)
    swap(deck, top, 2, 6, 2, r21, &x2)
    let pf3 = vqdmulhq_s32(pe3, low)
    let qf3 = vqdmulhq_s32(qe3, high)
    swap(deck, top, 3, 6, 2, r31, &x3)
    t3 = c3 &+ k.3
    let n3 = vaddhn_high_s32(vaddhn_s32(pf3, low), qf3, high)
    swap(deck, top, 0, 7, 3, r01, &x0)
    at.storeBytes(of: n2, toByteOffset: 224, as: SIMD8<Int16>.self)
    at.storeBytes(of: n3, toByteOffset: 240, as: SIMD8<Int16>.self)
    swap(deck, top, 1, 7, 3, r11, &x1)
    swap(deck, top, 2, 7, 3, r21, &x2)
    swap(deck, top, 3, 7, 3, r31, &x3)
    low = low &- k.5
    high = high &- k.5
    sq(p0, out, x0)
    sq(p1, out, x1)
    sq(p2, out, x2)
    sq(p3, out, x3)
    out += 8
    top -= 8
    at += 64
  }
  finishDeck(p0 + 384, deck)
  finishDeck(p1 + 384, deck + 448)
  finishDeck(p2 + 384, deck + 896)
  finishDeck(p3 + 384, deck + 1344)
}

@inline(never) func finishShuffle(_ shoe: P) {
  var state = shoe.load(fromByteOffset: 432, as: UInt32.self) &+ 384 &* STEP
  sb(shoe, 436, 0)
  withUnsafeTemporaryAllocation(byteCount: 32, alignment: 16) { buffer in
    let rest = buffer.baseAddress.unsafelyUnwrapped
    sv(rest, 0, lv(shoe, 400))
    sv(rest, 16, lv(shoe, 416))
    var left = 32
    while left > 0 {
      state = state &+ STEP
      var r = state
      r = (r ^ (r &>> 16)) &* 0x21f0aaad
      r = (r ^ (r &>> 15)) &* 0x735a2d97
      r ^= r &>> 15
      let at = Int(truncatingIfNeeded: (UInt64(r) &* UInt64(truncatingIfNeeded: left)) &>> 32)
      sb(shoe, 416 - left, lb(rest, at))
      sb(rest, at, lb(rest, left - 1))
      left -= 1
    }
  }
}

@inline(__always) func nibbles(_ found: V) -> UInt64 {
  let wide = vreinterpretq_u16_u8(found)
  return unsafeBitCast(vmovn_u16(wide &+ (wide &>> 4)), to: UInt64.self)
}

@inline(__always) func laneMask(_ g: P) -> UInt64 {
  var a = vpaddq_u8(av(g, TODO) & BITS, av(g, 1024 + TODO) & BITS)
  let b = vpaddq_u8(av(g, 2048 + TODO) & BITS, av(g, 3072 + TODO) & BITS)
  a = vpaddq_u8(a, b)
  return unsafeBitCast(vpaddq_u8(a, a), to: SIMD2<UInt64>.self)[0]
}

@inline(__always) func bets(_ count: SIMD8<Int8>, _ pos: SIMD8<UInt16>, _ end: SIMD8<UInt16>) -> V {
  let scaled = vmull_s8(count, SIMD8<Int8>(repeating: 52)), left = vreinterpretq_s16_u16(end &- pos)
  let trues = vcvtq_s16_f16(vdivq_f16(vcvtq_f16_s16(scaled), vcvtq_f16_s16(left)))
  return vreinterpretq_u8_s16(trues &+ (vmlsq_s16(scaled, trues, left) &>> 15))
}

@inline(__always) func deal(_ g: P, _ shoes: P) {
  let live = av(g, LIVE)
  var count = av(g, COUNT)
  var pos0 = g.load(fromByteOffset: POS, as: SIMD8<UInt16>.self), pos1 = g.load(fromByteOffset: POS + 16, as: SIMD8<UInt16>.self)
  let wide = vreinterpretq_s8_u8(count)
  let trues = vuzp1q_u8(bets(vget_low_s8(wide), pos0, g.load(fromByteOffset: LAST, as: SIMD8<UInt16>.self)),
                        bets(vget_high_s8(wide), pos1, g.load(fromByteOffset: LAST + 16, as: SIMD8<UInt16>.self)))
  let bet = vreinterpretq_u8_s8(vmaxq_s8(vreinterpretq_s8_u8(trues &- n(1)), SIMD16<Int8>(repeating: 1)))
  sv(g, BETS, bet & live)
  let a0 = lv(shoes, Int(g.load(fromByteOffset: POS + 0, as: UInt16.self)))
  let a1 = lv(shoes, Int(g.load(fromByteOffset: POS + 2, as: UInt16.self)))
  let a2 = lv(shoes, Int(g.load(fromByteOffset: POS + 4, as: UInt16.self)))
  let a3 = lv(shoes, Int(g.load(fromByteOffset: POS + 6, as: UInt16.self)))
  let a4 = lv(shoes, Int(g.load(fromByteOffset: POS + 8, as: UInt16.self)))
  let a5 = lv(shoes, Int(g.load(fromByteOffset: POS + 10, as: UInt16.self)))
  let a6 = lv(shoes, Int(g.load(fromByteOffset: POS + 12, as: UInt16.self)))
  let a7 = lv(shoes, Int(g.load(fromByteOffset: POS + 14, as: UInt16.self)))
  let a8 = lv(shoes, Int(g.load(fromByteOffset: POS + 16, as: UInt16.self)))
  let a9 = lv(shoes, Int(g.load(fromByteOffset: POS + 18, as: UInt16.self)))
  let a10 = lv(shoes, Int(g.load(fromByteOffset: POS + 20, as: UInt16.self)))
  let a11 = lv(shoes, Int(g.load(fromByteOffset: POS + 22, as: UInt16.self)))
  let a12 = lv(shoes, Int(g.load(fromByteOffset: POS + 24, as: UInt16.self)))
  let a13 = lv(shoes, Int(g.load(fromByteOffset: POS + 26, as: UInt16.self)))
  let a14 = lv(shoes, Int(g.load(fromByteOffset: POS + 28, as: UInt16.self)))
  let a15 = lv(shoes, Int(g.load(fromByteOffset: POS + 30, as: UInt16.self)))
  let b0 = vzip1q_u8(a0, a8), b1 = vzip2q_u8(a0, a8)
  let b2 = vzip1q_u8(a1, a9), b3 = vzip2q_u8(a1, a9)
  let b4 = vzip1q_u8(a2, a10), b5 = vzip2q_u8(a2, a10)
  let b6 = vzip1q_u8(a3, a11), b7 = vzip2q_u8(a3, a11)
  let b8 = vzip1q_u8(a4, a12), b9 = vzip2q_u8(a4, a12)
  let b10 = vzip1q_u8(a5, a13), b11 = vzip2q_u8(a5, a13)
  let b12 = vzip1q_u8(a6, a14), b13 = vzip2q_u8(a6, a14)
  let b14 = vzip1q_u8(a7, a15), b15 = vzip2q_u8(a7, a15)
  let c0 = vzip1q_u8(b0, b8), c1 = vzip2q_u8(b0, b8)
  let c2 = vzip1q_u8(b1, b9), c3 = vzip2q_u8(b1, b9)
  let c4 = vzip1q_u8(b2, b10), c5 = vzip2q_u8(b2, b10)
  let c6 = vzip1q_u8(b3, b11), c7 = vzip2q_u8(b3, b11)
  let c8 = vzip1q_u8(b4, b12), c9 = vzip2q_u8(b4, b12)
  let c10 = vzip1q_u8(b5, b13), c11 = vzip2q_u8(b5, b13)
  let c12 = vzip1q_u8(b6, b14), c13 = vzip2q_u8(b6, b14)
  let c14 = vzip1q_u8(b7, b15), c15 = vzip2q_u8(b7, b15)
  let d0 = vzip1q_u8(c0, c8), d1 = vzip2q_u8(c0, c8)
  let d2 = vzip1q_u8(c1, c9), d3 = vzip2q_u8(c1, c9)
  let d4 = vzip1q_u8(c2, c10), d5 = vzip2q_u8(c2, c10)
  let d6 = vzip1q_u8(c3, c11), d7 = vzip2q_u8(c3, c11)
  let d8 = vzip1q_u8(c4, c12), d9 = vzip2q_u8(c4, c12)
  let d10 = vzip1q_u8(c5, c13), d11 = vzip2q_u8(c5, c13)
  let d12 = vzip1q_u8(c6, c14), d13 = vzip2q_u8(c6, c14)
  let d14 = vzip1q_u8(c7, c15), d15 = vzip2q_u8(c7, c15)
  let e0 = vzip1q_u8(d0, d8), e1 = vzip2q_u8(d0, d8)
  let e2 = vzip1q_u8(d1, d9), e3 = vzip2q_u8(d1, d9)
  let e4 = vzip1q_u8(d2, d10), e5 = vzip2q_u8(d2, d10)
  let e6 = vzip1q_u8(d3, d11), e7 = vzip2q_u8(d3, d11)
  let e8 = vzip1q_u8(d4, d12), e9 = vzip2q_u8(d4, d12)
  let e10 = vzip1q_u8(d5, d13), e11 = vzip2q_u8(d5, d13)
  let e12 = vzip1q_u8(d6, d14), e13 = vzip2q_u8(d6, d14)
  let e14 = vzip1q_u8(d7, d15)
  sv(g, 0, e0)
  sv(g, 16, e1)
  sv(g, 32, e2)
  sv(g, 48, e3)
  sv(g, 64, e4)
  sv(g, 80, e5)
  sv(g, 96, e6)
  sv(g, 112, e7)
  sv(g, 128, e8)
  sv(g, 144, e9)
  sv(g, 160, e10)
  sv(g, 176, e11)
  sv(g, 192, e12)
  sv(g, 208, e13)
  sv(g, 224, e14)
  let up = e5, hole = e11
  count = count &+ vqtbl1q_u8(HILO, e0)
  count = count &+ vqtbl1q_u8(HILO, e1)
  count = count &+ vqtbl1q_u8(HILO, e2)
  count = count &+ vqtbl1q_u8(HILO, e3)
  count = count &+ vqtbl1q_u8(HILO, e4)
  count = count &+ vqtbl1q_u8(HILO, e5)
  count = count &+ vqtbl1q_u8(HILO, e6)
  count = count &+ vqtbl1q_u8(HILO, e7)
  count = count &+ vqtbl1q_u8(HILO, e8)
  count = count &+ vqtbl1q_u8(HILO, e9)
  count = count &+ vqtbl1q_u8(HILO, e10)
  count = count &+ vqtbl1q_u8(HILO, e11)
  sv(g, COUNT, count)
  let natural = vceqq_u8(up &+ hole, vqtbl1q_u8(ACE11, vminq_u8(up, hole)))
  let rule = vornq_u8(up, vbicq_u8(live, natural))
  sv(g, HARD, vqtbl1q_u8(HARD_LIMITS, rule))
  sv(g, SOFT, vqtbl1q_u8(SOFT_LIMITS, rule))
  sv(g, SPLITS, vqtbl1q_u8(SPLIT_RANKS, rule))
  sv(g, DOUBLES, vqtbl1q_u8(DOUBLE_HANDS, rule))
  let used = live & n(12)
  pos0 = vaddw_u8(pos0, vget_low_u8(used))
  pos1 = vaddw_high_u8(pos1, used)
  g.storeBytes(of: pos0, toByteOffset: POS, as: SIMD8<UInt16>.self)
  g.storeBytes(of: pos1, toByteOffset: POS + 16, as: SIMD8<UInt16>.self)
  sv(g, XNEEDED, n(0))
  sv(g, XCOUNT, n(0))
}

@inline(__always) func gather(_ g: P, _ shoes: P, _ i: Int) -> V {
  let q = g.load(fromByteOffset: POS + 8 * i, as: UInt64.self)
  let a = UInt64(shoes.loadUnaligned(fromByteOffset: Int(q & 0xffff), as: UInt32.self)), b = UInt64(shoes.loadUnaligned(fromByteOffset: Int(q &>> 16 & 0xffff), as: UInt32.self))
  let c = UInt64(shoes.loadUnaligned(fromByteOffset: Int(q &>> 32 & 0xffff), as: UInt32.self)), d = UInt64(shoes.loadUnaligned(fromByteOffset: Int(q &>> 48), as: UInt32.self))
  return unsafeBitCast(SIMD2<UInt64>(a | b &<< 32, c | d &<< 32), to: V.self)
}

@inline(__always) func drawThree(_ g: P, _ shoes: P, _ start: V, _ first: V, _ hard: V, _ soft: V, _ held: V, _ gathered: Bool) -> (V, V, V) {
  let c0: V, c1: V, c2: V
  if gathered {
    let x0 = gather(g, shoes, 0), x1 = gather(g, shoes, 1), x2 = gather(g, shoes, 2), x3 = gather(g, shoes, 3)
    let h0 = vuzp1q_u16(vreinterpretq_u16_u8(x0), vreinterpretq_u16_u8(x1)), h1 = vuzp1q_u16(vreinterpretq_u16_u8(x2), vreinterpretq_u16_u8(x3))
    let k0 = vuzp2q_u16(vreinterpretq_u16_u8(x0), vreinterpretq_u16_u8(x1)), k1 = vuzp2q_u16(vreinterpretq_u16_u8(x2), vreinterpretq_u16_u8(x3))
    c0 = vuzp1q_u8(vreinterpretq_u8_u16(h0), vreinterpretq_u8_u16(h1))
    c1 = vuzp2q_u8(vreinterpretq_u8_u16(h0), vreinterpretq_u8_u16(h1))
    c2 = vuzp1q_u8(vreinterpretq_u8_u16(k0), vreinterpretq_u8_u16(k1))
  } else {
    c0 = av(g, 192)
    c1 = av(g, 208)
    c2 = av(g, 224)
  }
  var total = start, drawing = first, count = av(g, COUNT), eleven = held
  var draws = drawing
  var c = c0 & drawing
  total = total &+ c
  eleven = eleven | vqtbl1q_u8(ACE11, c)
  count = count &+ vqtbl1q_u8(HILO, c)
  drawing = vcgtq_u8(vbslq_u8(vcgtq_u8(total, eleven), hard, soft), total)
  draws = draws &+ drawing
  c = c1 & drawing
  total = total &+ c
  eleven = eleven | vqtbl1q_u8(ACE11, c)
  count = count &+ vqtbl1q_u8(HILO, c)
  drawing = vcgtq_u8(vbslq_u8(vcgtq_u8(total, eleven), hard, soft), total)
  draws = draws &+ drawing
  c = c2 & drawing
  total = total &+ c
  eleven = eleven | vqtbl1q_u8(ACE11, c)
  count = count &+ vqtbl1q_u8(HILO, c)
  let isHard = vcgtq_u8(total, eleven)
  drawing = vcgtq_u8(vbslq_u8(isHard, hard, soft), total)
  let moved = vreinterpretq_s8_u8(draws)
  g.storeBytes(of: vsubw_s8(g.load(fromByteOffset: POS, as: SIMD8<Int16>.self), vget_low_s8(moved)), toByteOffset: POS, as: SIMD8<Int16>.self)
  g.storeBytes(of: vsubw_high_s8(g.load(fromByteOffset: POS + 16, as: SIMD8<Int16>.self), moved), toByteOffset: POS + 16, as: SIMD8<Int16>.self)
  sv(g, COUNT, count)
  sv(g, TOTAL, total)
  sv(g, IS_HARD, isHard)
  return (total, isHard, drawing)
}

@inline(__always) func playSeat(_ half: P, _ shoes: P, _ seat: Int) -> UInt64 {
  var g = half + 3072, base = shoes + 21504, i = 4, found = n(0)
  let two = av(half, TWO)
  repeat {
    let first = av(g, 16 * seat), second = av(g, 16 * seat + 96)
    let total = first &+ second, eleven = vqtbl1q_u8(ACE11, vminq_u8(first, second))
    let isHard = vcgtq_u8(total, eleven), natural = vceqq_u8(total, eleven)
    let bit = vqtbl2q_u8(uint8x16x2_t(val: (HAND_LOW, HAND_HIGH)), vmlaq_u8(total, eleven, two))
    let doubled = vtstq_u8(av(g, DOUBLES), bit)
    let pair = vceqq_u8(first, second) & first
    let split = vtstq_u8(av(g, SPLITS), vqtbl1q_u8(RANK_BITS, pair))
    let special = vqaddq_u8(split, doubled), hard0 = av(g, HARD), soft0 = av(g, SOFT)
    let drawing = vbicq_u8(vcgtq_u8(vbslq_u8(isHard, hard0, soft0), total), split) | doubled
    let h = drawThree(g, base, total, drawing, vqsubq_u8(hard0, special), vqsubq_u8(soft0, special), eleven, seat > 0)
    let todo = split | (seat > 1 ? vbslq_u8(doubled, vceqq_u8(h.0, total), h.2) : h.2)
    let value = vmlaq_u8(vbcaxq_u8(n(84), n(84 ^ 104), h.1), h.0, two)
    let stake = vbslq_u8(doubled, n(4), two &- natural)
    found = (found &+ found) &- todo
    sv(g, SPLIT, split)
    sv(g, SCORE + 32 * seat, value &- natural)
    sv(g, STAKE + 32 * seat, stake)
    g -= 1024
    base -= 7168
    i -= 1
  } while i != 0
  return nibbles(found)
}

@inline(never) func playDealer(_ half: P, _ shoes: P) -> UInt64 {
  var g = half + 3072, base = shoes + 21504, i = 4, found = n(0)
  let two = av(half, TWO)
  repeat {
    let first = av(g, 80), second = av(g, 176)
    let total = first &+ second, eleven = vqtbl1q_u8(ACE11, vminq_u8(first, second))
    let isHard = vcgtq_u8(total, eleven), natural = vceqq_u8(total, eleven)
    let least = vminq_u8(vminq_u8(vminq_u8(av(g, SCORE), av(g, SCORE + 32)), vminq_u8(av(g, SCORE + 64), av(g, SCORE + 96))), av(g, SCORE + 128))
    let extra = av(g, XNEEDED)
    let wanted = (vcgtq_u8(n(127), least) | vtstq_u8(extra, extra)) & av(g, LIVE)
    let hard = wanted & n(17), soft = wanted & n(7)
    let h = drawThree(g, base, total, vcgtq_u8(vbslq_u8(isHard, hard, soft), total), hard, soft, eleven, true)
    let value = vmlaq_u8(vbcaxq_u8(n(84), n(84 ^ 104), h.1), h.0, two)
    sv(g, SCORE + 160, vreinterpretq_u8_s8(vmaxq_s8(vreinterpretq_s8_u8(value), SIMD16<Int8>(repeating: 86))) &- natural)
    found = (found &+ found) &- h.2
    g -= 1024
    base -= 7168
    i -= 1
  } while i != 0
  return nibbles(found)
}

@inline(never) func seat0(_ g: P, _ s: P) -> UInt64 { playSeat(g, s, 0) }
@inline(never) func seat1(_ g: P, _ s: P) -> UInt64 { playSeat(g, s, 1) }
@inline(never) func seat2(_ g: P, _ s: P) -> UInt64 { playSeat(g, s, 2) }
@inline(never) func seat3(_ g: P, _ s: P) -> UInt64 { playSeat(g, s, 3) }
@inline(never) func seat4(_ g: P, _ s: P) -> UInt64 { playSeat(g, s, 4) }

@inline(__always) func drawOne(_ states: P, _ state: inout UInt32, _ at: inout P) {
  let drew = ub(states, Int(truncatingIfNeeded: state &* 16) + Int(lb(at, 0))), done = state & 0x80
  at += done == 0 ? 1 : 0
  state = done != 0 ? state : drew
}

@inline(__always) func countCards(_ start: P, _ cards: Int) -> UInt8 {
  var count: UInt8 = 0, from = start, left = cards
  repeat {
    let c = vqtbl1q_u8(HILO, lv(from, 0)) & vcgtq_u8(n(UInt8(truncatingIfNeeded: left > 16 ? 16 : left)), LANE)
    count = count &+ vaddvq_u8(c)
    from += 16
    left -= 16
  } while _slowPath(left > 0)
  return count
}

@inline(never) func playOut(_ g: P, _ lane: Int, _ shoe: P, _ position: P, _ states: P, _ hand: UInt32, _ seat: Int, _ id: UInt32, _ before: P) -> (P, P, UInt32, UInt32) {
  let split = ub(g, SPLIT + lane) & 1, rank = split != 0 ? ub(g, seat * 16 + lane) : 32
  var from = position, start = hand
  while true {
    let opening = states + Int(start) * 16
    var at = from, end = before, alive: UInt32 = 0, state: UInt32 = 0
    var pending = 1 &+ split, splits: UInt32 = rank == 1 ? 0 : 2
    while pending != 0 {
      let card = lb(at, 0)
      at += 1
      state = ub(opening, Int(card))
      if UInt32(card) == rank && splits != 0 {
        splits = splits &- 1
        pending = pending &+ 1
        continue
      }
      drawOne(states, &state, &at)
      drawOne(states, &state, &at)
      while _slowPath(state & 0x80 == 0) { drawOne(states, &state, &at) }
      alive |= state
      pending = pending &- 1
      if pending != 0 {
        end.storeBytes(of: id, as: UInt32.self)
        end.storeBytes(of: state, toByteOffset: 4, as: UInt32.self)
        end += 16
      }
    }
    if at - shoe <= (seat == 0 ? 381 : 384) || lb(shoe, 436) == 0 { return (at, end, state, alive) }
    finishShuffle(shoe)
    if from - shoe > 384 {
      from = shoe + 384
      if lb(g, STAKE + 32 * seat + lane) == 4 { start = start &+ 40 }
    }
  }
}

@inline(never) func finishHands(_ half: P, _ shoes: P, _ todo: UInt64, _ seat: UInt32, _ next: P, _ m: P) -> P {
  var mask = todo, end = next
  let limit = seat == 0 ? 381 : 384
  while mask != 0 {
    let bit = mask.trailingZeroBitCount, lane = bit &>> 2, group = bit & 3
    let g = half + group * 1024
    mask &= mask &- 1
    let base = shoes + group * 7168, shoe = base + lane * 448
    let split = Int(lb(g, SPLIT + lane)), rank = Int(lb(g, Int(seat) * 16 + lane)) & split
    let plain = Int(lb(g, TOTAL + lane)) &+ (~Int(lb(g, IS_HARD + lane)) & 20)
    let start = ((rank &+ 80) ^ plain) & split ^ plain
    let states = m + STATES + Int(lb(g, 80 + lane)) * 1536
    let from = base + lh(g, POS + 2 * lane), opening = states + start * 16
    let same = rank < 2 ? 32 : rank, id = UInt32(truncatingIfNeeded: g - m + lane)
    var at = from + (split & 1)
    var end1 = end, state: UInt32 = 0, alive: UInt32 = 0
    hand: do {
      fast: do {
        let first = Int(lb(at, -1))
        if _slowPath(first == same) { break fast }
        var state0 = ub(states, (rank &+ 80) * 16 + first)
        drawOne(states, &state0, &at)
        drawOne(states, &state0, &at)
        end.storeBytes(of: id, as: UInt32.self)
        end.storeBytes(of: state0, toByteOffset: 4, as: UInt32.self)
        let second = Int(lb(at, 0))
        if _slowPath(second == same) { break fast }
        at += 1
        state = ub(opening, second)
        drawOne(states, &state, &at)
        drawOne(states, &state, &at)
        alive = state0 | state
        if _slowPath((state0 & state & 0x80 == 0 ? 1 : 0) | (at - shoe > limit ? 1 : 0) != 0) { break fast }
        end1 = end + (split & 1) * 16
        break hand
      }
      (at, end1, state, alive) = playOut(g, lane, shoe, from, states, UInt32(truncatingIfNeeded: start), Int(seat), id, end)
    }
    end = end1
    sb(g, SCORE + 32 * Int(seat) + lane, UInt8(truncatingIfNeeded: state & 31 != 0 ? 84 &+ 2 &* (state & 31) : 255))
    sb(g, STAKE + 32 * Int(seat) + lane, UInt8(truncatingIfNeeded: 2 &+ (state &>> 4 & 2)))
    sb(g, XCOUNT + lane, lb(g, XCOUNT + lane) &+ countCards(from, at - from))
    sb(g, XNEEDED + lane, lb(g, XNEEDED + lane) | UInt8(truncatingIfNeeded: alive & 31))
    sh(g, POS + 2 * lane, at - base)
  }
  return end
}

@inline(never) func finishDealer(_ half: P, _ shoes: P, _ todo: UInt64, _ states: P) {
  var mask = todo
  while mask != 0 {
    let bit = mask.trailingZeroBitCount, lane = bit &>> 2, group = bit & 3
    let g = half + group * 1024
    mask &= mask &- 1
    let base = shoes + group * 7168, shoe = base + lane * 448
    let start = ub(g, TOTAL + lane) &+ (~ub(g, IS_HARD + lane) & 20)
    var from = base + lh(g, POS + 2 * lane)
    if _slowPath(from - shoe > 384) && lb(shoe, 436) != 0 {
      finishShuffle(shoe)
      from = shoe + 384
    }
    var at = from, state = start
    while true {
      at = from
      state = start
      drawOne(states, &state, &at)
      drawOne(states, &state, &at)
      drawOne(states, &state, &at)
      while _slowPath(state & 0x80 == 0) { drawOne(states, &state, &at) }
      if _slowPath(at - shoe > 384) && lb(shoe, 436) != 0 {
        finishShuffle(shoe)
        continue
      }
      break
    }
    let score = UInt8(truncatingIfNeeded: state & 31)
    sb(g, SCORE + 160 + lane, 84 &+ 2 &* (score != 0 ? score : 1))
    sb(g, XCOUNT + lane, lb(g, XCOUNT + lane) &+ countCards(from, at - from))
    sh(g, POS + 2 * lane, at - base)
  }
}

@inline(__always) func settle(_ g: P, _ i: Int, _ dealer: SIMD16<Int8>, _ bet: SIMD16<Int8>, _ won: inout S) {
  let score = ab(g, SCORE + 32 * i)
  let sign = vcgtq_s8(dealer, score) &- vcgtq_s8(score, dealer)
  won = vdotq_s32(won, bet, vreinterpretq_s8_u8(sign &* av(g, STAKE + 32 * i)))
}

@inline(never) func playRound(_ m: P) -> (UInt64, UInt64, UInt32) {
  let a = m, b = m + 4096, sa = m + SHOES, sb = m + SHOES + 28672, states = m + STATES
  var i = 0
  while i < 8 {
    deal(m + i * 1024, sa + i * 7168)
    i += 1
  }
  let e0 = m + EXTRAS
  var end = e0 + 16
  var ma = seat0(a, sa), mb = seat0(b, sb)
  end = finishHands(a, sa, ma, 0, end, m)
  ma = seat1(a, sa)
  end = finishHands(b, sb, mb, 0, end, m)
  let e1 = end - 16
  mb = seat1(b, sb)
  end = finishHands(a, sa, ma, 1, end, m)
  ma = seat2(a, sa)
  end = finishHands(b, sb, mb, 1, end, m)
  let e2 = end - 16
  mb = seat2(b, sb)
  end = finishHands(a, sa, ma, 2, end, m)
  ma = seat3(a, sa)
  end = finishHands(b, sb, mb, 2, end, m)
  let e3 = end - 16
  mb = seat3(b, sb)
  end = finishHands(a, sa, ma, 3, end, m)
  ma = seat4(a, sa)
  end = finishHands(b, sb, mb, 3, end, m)
  let e4 = end - 16
  mb = seat4(b, sb)
  end = finishHands(a, sa, ma, 4, end, m)
  ma = playDealer(a, sa)
  end = finishHands(b, sb, mb, 4, end, m)
  let e5 = end - 16
  mb = playDealer(b, sb)
  finishDealer(a, sa, ma, states)
  finishDealer(b, sb, mb, states)

  var w0 = S(repeating: 0), w1 = w0, w2 = w0, w3 = w0, w4 = w0
  var played = n(0)
  var g = m
  i = 8
  repeat {
    let dealer = ab(g, SCORE + 160), bet = vreinterpretq_s8_u8(av(g, BETS))
    settle(g, 0, dealer, bet, &w0)
    settle(g, 1, dealer, bet, &w1)
    settle(g, 2, dealer, bet, &w2)
    settle(g, 3, dealer, bet, &w3)
    settle(g, 4, dealer, bet, &w4)
    let live = av(g, LIVE)
    sv(g, COUNT, av(g, COUNT) &+ av(g, XCOUNT))
    var open = vuzp1q_u8(vreinterpretq_u8_u16(vqsubq_u16(g.load(fromByteOffset: LAST, as: SIMD8<UInt16>.self), g.load(fromByteOffset: POS, as: SIMD8<UInt16>.self)) &>> 1),
                         vreinterpretq_u8_u16(vqsubq_u16(g.load(fromByteOffset: LAST + 16, as: SIMD8<UInt16>.self), g.load(fromByteOffset: POS + 16, as: SIMD8<UInt16>.self)) &>> 1))
    open = vcgeq_u8(open, n(26))
    let rounds = av(g, ROUNDS) &+ live
    open = open & vtstq_u8(rounds, rounds) & live
    played = played &- live
    sv(g, LIVE, open)
    sv(g, ROUNDS, rounds)
    sv(g, TODO, vbicq_u8(live, open))
    g += 1024
    i -= 1
  } while i != 0
  let totals = (m + TOTALS).assumingMemoryBound(to: Int64.self)
  totals[0] &+= vaddlvq_s32(w0)
  totals[1] &+= vaddlvq_s32(w1)
  totals[2] &+= vaddlvq_s32(w2)
  totals[3] &+= vaddlvq_s32(w3)
  totals[4] &+= vaddlvq_s32(w4)
  var e = e0 + 16, sum: Int64 = 0
  while e < end {
    let g = m + Int(e.load(as: UInt32.self)), hand = e.load(fromByteOffset: 4, as: UInt32.self)
    let score = 84 &+ 2 &* (hand & 31), dealer = ub(g, SCORE + 160)
    var win = Int64(lb(g, BETS)) &<< Int64(hand &>> 5 & 1)
    win = score == dealer ? 0 : win
    sum = sum &+ (score < dealer ? 0 &- win : win)
    e.storeBytes(of: sum, toByteOffset: 8, as: Int64.self)
    e += 16
  }
  totals[0] &+= 2 &* (e1.load(fromByteOffset: 8, as: Int64.self) &- e0.load(fromByteOffset: 8, as: Int64.self))
  totals[1] &+= 2 &* (e2.load(fromByteOffset: 8, as: Int64.self) &- e1.load(fromByteOffset: 8, as: Int64.self))
  totals[2] &+= 2 &* (e3.load(fromByteOffset: 8, as: Int64.self) &- e2.load(fromByteOffset: 8, as: Int64.self))
  totals[3] &+= 2 &* (e4.load(fromByteOffset: 8, as: Int64.self) &- e3.load(fromByteOffset: 8, as: Int64.self))
  totals[4] &+= 2 &* (e5.load(fromByteOffset: 8, as: Int64.self) &- e4.load(fromByteOffset: 8, as: Int64.self))
  return (laneMask(a), laneMask(b), UInt32(vaddlvq_u8(played)))
}

@inline(__always) func openLane(_ m: P, _ lane: Int) -> P {
  let g = m + (lane &>> 4) * 1024, l = lane & 15
  sh(g, POS + 2 * l, l * 448)
  sb(g, COUNT + l, 0)
  sb(g, LIVE + l, 255)
  sb(g, ROUNDS + l, 255)
  return m + SHOES + lane * 448
}

@inline(__always) func startFour(_ m: P, _ a: Int, _ b: Int, _ c: Int, _ d: Int, _ seed: inout UInt32) {
  shuffleFour(openLane(m, a), openLane(m, b), openLane(m, c), openLane(m, d), seed, m + DECKS)
  seed = seed &+ 1660 &* STEP
}

@inline(__always) func nextLane(_ a: inout UInt64, _ b: inout UInt64) -> Int {
  let low = a != 0, bits = low ? a : b, lane = bits.trailingZeroBitCount &+ (low ? 0 : 64)
  let rest = bits & (bits &- 1)
  a = low ? rest : a
  b = low ? b : rest
  return lane
}

@inline(never) func fill(_ m: P, _ start: UInt32) -> UInt32 {
  var i = 0, seed = start
  while i < 128 {
    startFour(m, i, i + 1, i + 2, i + 3, &seed)
    i += 4
  }
  return seed
}

@inline(never) func progress(_ percent: Int) {
  withUnsafeTemporaryAllocation(byteCount: 32, alignment: 8) { buffer in
    let p = buffer.baseAddress.unsafelyUnwrapped
    p.copyMemory(from: UnsafeRawPointer(("\tProgress: " as StaticString).utf8Start), byteCount: 11)
    var at = 11
    if percent > 99 { sb(p, at, 49); at += 1 }
    if percent > 9 { sb(p, at, UInt8(truncatingIfNeeded: 48 + percent / 10 % 10)); at += 1 }
    sb(p, at, UInt8(truncatingIfNeeded: 48 + percent % 10))
    sb(p, at + 1, 37)
    sb(p, at + 2, 13)
    _ = write(2, p, at + 3)
  }
}

@inline(never) func simulate(_ m: P, _ rounds: Int, _ start: UInt32) {
  var seed = start
  buildNextStates(m)
  setConstants(m + DECKS)
  prime(m + DECKS, start)
  var i = 0
  while i < 128 {
    sh(m + (i &>> 4) * 1024, LAST + 2 * (i & 15), (i & 15) * 448 + 416)
    i += 1
  }
  sv(m, TWO, n(2))
  sv(m, 4096 + TWO, n(2))
  let interval = rounds > 1000 ? rounds / 100 : Int.max >> 1
  var next = interval, played = 0
  if rounds >= 7936 {
    var a: UInt64 = 0, b: UInt64 = 0
    seed = fill(m, seed)
    while true {
      let r = playRound(m)
      if r.2 == 0 { break }
      played += Int(r.2)
      while next <= played {
        progress(next * 100 / rounds)
        next += interval
      }
      if played + 3968 > rounds { continue }
      a |= r.0
      b |= r.1
      var count = a.nonzeroBitCount + b.nonzeroBitCount
      while count >= 4 {
        let l0 = nextLane(&a, &b), l1 = nextLane(&a, &b), l2 = nextLane(&a, &b), l3 = nextLane(&a, &b)
        startFour(m, l0, l1, l2, l3, &seed)
        count -= 4
      }
    }
  }
  while played < rounds {
    let totals = (m + TOTALS).assumingMemoryBound(to: Int64.self)
    let saved = (totals[0], totals[1], totals[2], totals[3], totals[4])
    var batch = 0
    seed = fill(m, seed)
    while true {
      let r = playRound(m)
      if r.2 == 0 { break }
      batch += Int(r.2)
    }
    if batch > rounds - played {
      batch = rounds - played
      totals[0] = saved.0
      totals[1] = saved.1
      totals[2] = saved.2
      totals[3] = saved.3
      totals[4] = saved.4
      var left = batch
      i = 0
      while i < 128 {
        let g = m + (i &>> 4) * 1024, l = i & 15
        var limit = 255 - Int(lb(g, ROUNDS + l))
        if limit > left { limit = left }
        left -= limit
        sb(g, ROUNDS + l, UInt8(truncatingIfNeeded: limit))
        sb(g, LIVE + l, limit != 0 ? 255 : 0)
        sb(g, COUNT + l, 0)
        sh(g, POS + 2 * l, l * 448)
        i += 1
      }
      while playRound(m).2 != 0 {}
    }
    played += batch
    while next <= played {
      progress(next * 100 / rounds)
      next += interval
    }
  }
}
