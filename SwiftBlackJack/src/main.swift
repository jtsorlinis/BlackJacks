import Darwin

func fixed(_ value: Double, _ digits: Int32) -> String {
    var buffer = [CChar](repeating: 0, count: 64)
    _ = withVaList([digits, value]) { vsnprintf(&buffer, buffer.count, "%.*f", $0) }
    return String(cString: buffer)
}

func main() {
    let numOfPlayers = 5
    let numOfDecks = 8
    let betSize = 10
    let minCards = 52

    var rounds = 1000000

    if CommandLine.arguments.count == 2 {
        rounds = Int(CommandLine.arguments[1])!
    }

    var table1 = Table(numOfPlayers, numOfDecks, betSize, minCards)
    table1.mCardPile.shuffle()

    let clock = ContinuousClock()
    let start = clock.now

    for x in 1..<rounds + 1 {
        if verbose {
            print("Round \(x)")
        }
        if !verbose && rounds > 1000 && x % (rounds / 100) == 0 {
            fputs("\tProgress: \(x * 100 / rounds)%\r", stderr)
        }

        table1.startRound()
        table1.checkEarnings()
    }

    table1.clear()

    for player in table1.mPlayers {
        print("Player \(player.mPlayerNum) earnings: \(Int(player.mEarnings))\t\tReturn: \(fixed(player.mEarnings / (Double(rounds) * Double(betSize)) * 100, 2))%")
    }
    print("Casino earnings: \(Int(table1.mCasinoEarnings))")
    let elapsed = start.duration(to: clock.now).components
    let seconds = Double(elapsed.seconds) + Double(elapsed.attoseconds) * 1e-18
    print("Played \(rounds) rounds in \(fixed(seconds, 3)) seconds")
}

main()
