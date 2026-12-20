import Darwin

let bet = 10
private let players = 5, maxHands = 4, cards = 8 * 52, cutCards = 52

private func needsDealer(_ score: Int) -> Bool {
    score > natural && score != doubledOffset
}

struct Engine {
    private let tables = Tables()

    private typealias Seats = InlineArray<5, Int>
    private typealias Extras = InlineArray<15, (seat: Int, score: Int)>
    private typealias Shoe = InlineArray<417, UInt8>

    private var original = Shoe(repeating: 10)
    private var shoe = Shoe(repeating: 10)
    private var used = 0, runningCount = 0
    private var extras = Extras(repeating: (0, 0))
    private var extraCount = 0

    init() {
        precondition(shoe.count == cards + 1)
        precondition(extras.count == players * (maxHands - 1))
        let values: [UInt8] = [11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10]
        for i in 0..<cards { original[cards - 1 - i] = values[i % 13] }
    }

    private mutating func shuffle(_ seed: inout UInt64) {
        used = 0
        runningCount = 0
        shoe = original
        var targets = InlineArray<5, Int>(repeating: 0)
        for i in stride(from: 0, to: cards - 1, by: targets.count) {
            let size = min(targets.count, cards - 1 - i)
            for k in 0..<size {
                targets[k] = cards - 1 - indexBelow(cards - i - k, &seed)
            }
            for k in 0..<size {
                shoe.swapAt(i + k, targets[k])
            }
        }
    }

    @inline(__always)
    private func indexBelow(_ bound: Int, _ seed: inout UInt64) -> Int {
        let n = UInt64(bound)
        while true {
            seed &+= 0xa0761d6478bd642f
            let x = seed.multipliedFullWidth(by: seed ^ 0xe7037ed1a0b428db)
            let m = (x.high ^ x.low).multipliedFullWidth(by: n)
            if m.low >= n || m.low >= (0 &- n) % n { return Int(m.high) }
        }
    }

    @inline(__always)
    private mutating func takeCard() -> Int {
        precondition(used < cards, "Shoe exhausted")
        let card = shoe[used]
        used += 1
        return Int(card)
    }

    @inline(__always)
    private mutating func finishHand(_ strategy: Strategy, _ state: Int) -> Int {
        var score = state
        while score >= hitBase {
            let next = strategy.draw[score * rowSize + takeCard()]
            runningCount += Int(next.countDelta)
            score = Int(next.state)
        }
        return score
    }

    private mutating func splitHand(_ strategy: Strategy, _ rank: Int, _ seat: Int) -> Int {
        var totalHands = 2, finished = 0, first = 0
        while finished < totalHands {
            let card = takeCard()
            runningCount += hiLo[card]
            var state = Int(strategy.opening[rank * rowSize + card].state)
            if rank == ace {
                state = card == ace ? 12 : ace + card
            } else if state == split {
                if totalHands < maxHands {
                    totalHands += 1
                    continue
                }
                state = strategy.withoutSplit[rank]
            }
            let score = finishHand(strategy, state)
            if finished == 0 {
                first = score
            } else {
                extras[extraCount] = (seat, score)
                extraCount += 1
            }
            finished += 1
        }
        return first
    }

    private mutating func playRound(_ earnings: inout Seats) {
        let halfBet = bet / 2 * max(1, runningCount * 52 / (cards - used) - 1)
        let start = used
        used += 2 * (players + 1)
        let upcard = Int(shoe[start + players])
        let dealer = tables.strategies[0], strategy = tables.strategies[upcard]
        let dealerOpening = dealer.opening[upcard * rowSize + Int(shoe[used - 1])]
        runningCount += Int(dealerOpening.countDelta)

        @inline(__always) func openingStep(_ rank: Int, _ seat: Int) -> Step {
            strategy.opening[rank * rowSize + Int(shoe[start + seat + players + 1])]
        }

        if dealerOpening.state == 21 {
            for i in 0..<players {
                let opening = openingStep(Int(shoe[start + i]), i)
                runningCount += Int(opening.countDelta)
                if opening.state != natural { earnings[i] -= 2 * halfBet }
            }
            return
        }
        extraCount = 0
        var dealerNeeded = false

        @inline(__always) func playSeat(_ i: Int) -> Int {
            let rank = Int(shoe[start + i])
            let opening = openingStep(rank, i)
            let next = strategy.draw[Int(opening.state) * rowSize + Int(shoe[used])]
            used += opening.state >= hitBase ? 1 : 0
            precondition(used <= cards, "Shoe exhausted")
            runningCount += Int(opening.countDelta) + Int(next.countDelta)
            var state = Int(next.state)
            if state >= split {
                state = state == split ? splitHand(strategy, rank, i) : finishHand(strategy, state)
            }
            dealerNeeded = dealerNeeded || needsDealer(state)
            return state
        }

        let scores: Seats = [playSeat(0), playSeat(1), playSeat(2), playSeat(3), playSeat(4)]
        for i in 0..<extraCount {
            dealerNeeded = dealerNeeded || needsDealer(extras[i].score)
        }
        let dealerTotal = dealerNeeded ? finishHand(dealer, Int(dealerOpening.state)) : bust
        let payoutRow = dealerTotal * scoreCount
        for i in 0..<players {
            earnings[i] += tables.payout[payoutRow + scores[i]] * halfBet
        }
        for i in 0..<extraCount {
            let hand = extras[i]
            earnings[hand.seat] += tables.payout[payoutRow + hand.score] * halfBet
        }
    }

    mutating func simulate(_ rounds: Int, _ initialSeed: UInt64) -> [Int] {
        let interval = rounds > 1000 ? rounds / 100 : 0
        var played = 0, nextProgress = interval, seed = initialSeed
        var earnings = Seats(repeating: 0)
        precondition(earnings.count == players)
        while played < rounds {
            shuffle(&seed)
            while played < rounds && cards - used >= cutCards {
                played += 1
                if played == nextProgress {
                    fputs("\tProgress: \(played * 100 / rounds)%\r", stderr)
                    nextProgress += interval
                }
                playRound(&earnings)
            }
        }
        return earnings.indices.map { earnings[$0] }
    }
}
