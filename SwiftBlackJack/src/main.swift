@_silgen_name("write") func write(_ file: Int32, _ from: UnsafeRawPointer, _ count: Int) -> Int
@_silgen_name("exit") func exit(_ code: Int32) -> Never
@_silgen_name("time") func time(_ out: UnsafeMutableRawPointer?) -> Int
@_silgen_name("clock_gettime_nsec_np") func clock(_ id: UInt32) -> UInt64
@_silgen_name("mmap") func mmap(_ at: UnsafeMutableRawPointer?, _ size: Int, _ protection: Int32, _ flags: Int32, _ file: Int32, _ offset: Int64) -> UnsafeMutableRawPointer
@_silgen_name("_NSGetArgc") func argumentCount() -> UnsafeMutablePointer<Int32>
@_silgen_name("_NSGetArgv") func arguments() -> UnsafeMutablePointer<UnsafeMutablePointer<UnsafeMutablePointer<Int8>?>>

@inline(never) func usage() -> Never {
  let text: StaticString = "Usage: SwiftBlackJack [rounds [seed]]\n"
  _ = write(2, text.utf8Start, text.utf8CodeUnitCount)
  exit(1)
}

@inline(never) func number(_ text: UnsafeMutablePointer<Int8>?, _ limit: Int) -> Int {
  guard var at = text else { usage() }
  var value = 0
  if at.pointee == 0 { usage() }
  while at.pointee != 0 {
    let digit = Int(at.pointee) - 48
    if digit < 0 || digit > 9 { usage() }
    value = value * 10 + digit
    if value > limit { usage() }
    at += 1
  }
  return value
}

@inline(never) func integer(_ out: inout P, _ value: UInt, _ width: Int) {
  withUnsafeTemporaryAllocation(byteCount: 32, alignment: 8) { buffer in
    let end = buffer.baseAddress.unsafelyUnwrapped + 32
    var p = end, v = value
    while v != 0 || end - p < width {
      p -= 1
      sb(p, 0, UInt8(truncatingIfNeeded: 48 + v % 10))
      v /= 10
    }
    out.copyMemory(from: p, byteCount: end - p)
    out += end - p
  }
}

@inline(__always) func text(_ out: inout P, _ value: StaticString) {
  out.copyMemory(from: value.utf8Start, byteCount: value.utf8CodeUnitCount)
  out += value.utf8CodeUnitCount
}

@inline(never) func signed(_ out: inout P, _ value: Int64) {
  if value < 0 { text(&out, "-") }
  integer(&out, UInt(value.magnitude), 1)
}

@inline(never) func fixed(_ out: inout P, _ value: Double, _ digits: Int) {
  let bits = value.bitPattern, exponent = Int(bits &>> 52 & 2047)
  if bits &>> 63 != 0 { text(&out, "-") }
  let scale: UInt = digits == 2 ? 100 : 1000
  let product = UInt((bits & 0xfffffffffffff) | (exponent != 0 ? 1 &<< 52 : 0)) &* scale
  let shift = 1075 - max(exponent, 1)
  var units: UInt = 0
  if shift <= 0 {
    units = product &<< UInt(-shift)
  } else if shift < 64 {
    units = product &>> UInt(shift)
    let rest = product & ((1 &<< UInt(shift)) &- 1), half: UInt = 1 &<< UInt(shift - 1)
    if rest > half || (rest == half && units & 1 != 0) { units += 1 }
  }
  integer(&out, units / scale, 1)
  text(&out, ".")
  integer(&out, units % scale, digits)
}

@inline(never) func run() {
  let count = Int(argumentCount().pointee), args = arguments().pointee
  if count > 3 { usage() }
  let rounds = count > 1 ? number(args[1], 0x7fffffff) : 1000000
  let seed = count > 2 ? UInt32(truncatingIfNeeded: number(args[2], 0xffffffff)) : UInt32(truncatingIfNeeded: time(nil))
  if rounds == 0 { usage() }
  let start = clock(6)
  let m = mmap(nil, MEMORY, 3, 0x1002, -1, 0)
  simulate(m, rounds, seed)
  let nanoseconds = clock(6) &- start
  let totals = (m + TOTALS).assumingMemoryBound(to: Int64.self)
  let buffer = m + EXTRAS
  var out = buffer, i = 0, casino: Int64 = 0
  while i < 5 {
    let earnings = totals[i] * 5
    casino -= earnings
    text(&out, "Player ")
    integer(&out, UInt(i + 1), 1)
    text(&out, " earnings: ")
    signed(&out, earnings)
    text(&out, "\t\tReturn: ")
    fixed(&out, Double(earnings) / (Double(rounds) * 10) * 100, 2)
    text(&out, "%\n")
    i += 1
  }
  text(&out, "Casino earnings: ")
  signed(&out, casino)
  text(&out, "\nPlayed ")
  integer(&out, UInt(rounds), 1)
  text(&out, " rounds in ")
  fixed(&out, Double(nanoseconds) / 1e9, 3)
  text(&out, " seconds\n")
  var from = buffer
  while from < out {
    let wrote = write(1, from, out - from)
    if wrote <= 0 { exit(1) }
    from += wrote
  }
}

run()
