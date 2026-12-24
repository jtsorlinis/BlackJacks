import Darwin

func fixed(_ value: Double, _ digits: Int32) -> String {
    var buffer = [CChar](repeating: 0, count: 64)
    _ = withVaList([digits, value]) { vsnprintf(&buffer, buffer.count, "%.*f", $0) }
    return String(cString: buffer)
}

func isUnsignedDecimal(_ text: String) -> Bool {
    !text.isEmpty && text.allSatisfy { $0.isASCII && $0.isNumber }
}

func main() {
    let args = CommandLine.arguments
    guard args.count <= 3,
          args.dropFirst().allSatisfy(isUnsignedDecimal),
          let rounds = Int(args.count > 1 ? args[1] : "1000000"),
          rounds > 0, rounds <= Int32.max,
          let seed = UInt32(args.count > 2 ? args[2] : String(time(nil))) else {
        fputs("Usage: SwiftBlackJack [rounds [seed]]\n", stderr)
        exit(1)
    }

    let clock = ContinuousClock()
    let start = clock.now
    var engine = Engine()
    let earnings = engine.simulate(rounds, seed)
    let elapsed = start.duration(to: clock.now).components
    let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) * 1e-18
    for (i, amount) in earnings.enumerated() {
        let percent = Double(amount) / (Double(rounds) * Double(bet)) * 100
        print("Player \(i + 1) earnings: \(amount)\t\tReturn: \(fixed(percent, 2))%")
    }
    print("Casino earnings: \(-earnings.reduce(0, +))")
    print("Played \(rounds) rounds in \(fixed(seconds, 3)) seconds")
}

main()
