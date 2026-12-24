import Darwin

let bet = 10
private let players = 5, maxHands = 4, deck = 52, cards = 8 * deck, cutCards = 52
private let cardsDealt = 2 * (players + 1)
private let maxRoundsPerShoe = (cards - cutCards) / cardsDealt + 1
private let gameCount = 64
private let seedStep: UInt32 = 0x9e3779b9

private typealias Shoe = InlineArray<416, UInt8>

private func splitmix32(_ x: UInt32) -> UInt32 {
    var t = (x ^ (x >> 16)) &* 0x21f0aaad
    t = (t ^ (t >> 15)) &* 0x735a2d97
    return t ^ (t >> 15)
}

private func shuffle(_ shoe: inout Shoe, _ seed: UInt32) {
    var targets = InlineArray<52, UInt32>(repeating: 0)
    for start in stride(from: 0, to: cards, by: deck) {
        for k in 0..<deck {
            let i = UInt32(truncatingIfNeeded: start &+ k)
            let random = UInt64(splitmix32(seed &+ (i &+ 1) &* seedStep))
            let index = (random &* UInt64(UInt32(cards) &- i)) >> 32
            targets[k] = UInt32(cards - 1) &- UInt32(truncatingIfNeeded: index)
        }
        for k in 0..<deck { shoe.swapAt(start + k, Int(targets[k])) }
    }
}

private struct Game {
    var shoe = Shoe(repeating: 0)
    var used = 0, runningCount = 0, halfBet = 0, deal = 0, strategy = standAll
    var hands = InlineArray<6, UInt8>(repeating: 0)
    var extras = InlineArray<15, (seat: Int, score: UInt8)>(repeating: (0, 0))
    var extraCount = 0
    var earnings = InlineArray<5, Int>(repeating: 0)

    @inline(__always)
    mutating func takeCard() -> Int {
        precondition(used < cards, "Shoe exhausted")
        let card = shoe[used]
        used += 1
        return Int(card)
    }

    @inline(__always)
    mutating func drawCard(_ tables: borrowing Tables, _ state: UInt8) -> UInt8 {
        let step = tables.draw[(strategy * stateCount + Int(state)) * rowSize + takeCard()]
        runningCount += Int(step.countDelta)
        return step.state
    }

    mutating func splitHand(_ tables: borrowing Tables, _ seat: Int) -> UInt8 {
        let rank = Int(shoe[deal + seat])
        var totalHands = 2, finished = 0, first: UInt8 = 0
        while finished < totalHands {
            let card = takeCard()
            runningCount += hiLo[card]
            var state = tables.opening[(strategy * ranks + rank) * rowSize + card].state
            if rank == ace {
                state = UInt8(card == ace ? 12 : ace + card)
            } else if state == split {
                if totalHands < maxHands {
                    totalHands += 1
                    continue
                }
                state = tables.withoutSplit[strategy * ranks + rank]
            }
            while state >= hitBase { state = drawCard(tables, state) }
            if finished == 0 {
                first = state
            } else {
                extras[extraCount] = (seat, state)
                extraCount += 1
            }
            finished += 1
        }
        return first
    }

    mutating func dealRound(_ tables: borrowing Tables) {
        halfBet = bet / 2 * max(1, runningCount * 52 / (cards - used) - 1)
        deal = used
        used += cardsDealt
        extraCount = 0
        let second = deal + players + 1
        let upcard = Int(shoe[deal + players])
        let dealerOpening = tables.opening[(dealer * ranks + upcard) * rowSize + Int(shoe[second + players])]
        strategy = dealerOpening.state == 21 ? standAll : upcard
        hands[players] = dealerOpening.state
        runningCount += Int(dealerOpening.countDelta)
        for seat in 0..<players {
            let row = (strategy * ranks + Int(shoe[deal + seat])) * rowSize
            let opening = tables.opening[row + Int(shoe[second + seat])]
            hands[seat] = opening.state
            runningCount += Int(opening.countDelta)
        }
    }

    mutating func startDealer() {
        var needed = false
        for i in 0..<players { needed = needed || hands[i] > doubledBust }
        for i in 0..<extraCount { needed = needed || extras[i].score > doubledBust }
        if !needed { hands[players] = UInt8(bust) }
        strategy = dealer
    }

    mutating func settle(_ tables: borrowing Tables) {
        let row = Int(hands[players]) * scoreCount
        for i in 0..<players { earnings[i] += tables.payouts[row + Int(hands[i])] * halfBet }
        for i in 0..<extraCount {
            let hand = extras[i]
            earnings[hand.seat] += tables.payouts[row + Int(hand.score)] * halfBet
        }
    }
}

struct Engine {
    private let tables = Tables()
    private var games = InlineArray<64, Game>(repeating: Game())
    private var active = InlineArray<64, Int>(repeating: 0)
    private var drawing = InlineArray<64, Int>(repeating: 0)

    init() {
        precondition(games.count == gameCount && active.count == gameCount && drawing.count == gameCount)
        precondition(games[0].shoe.count == cards && games[0].hands.count == players + 1)
        precondition(games[0].extras.count == players * (maxHands - 1) && games[0].earnings.count == players)
    }

    private mutating func finishHands(_ count: Int, _ seat: Int) {
        var unfinished = 0
        for i in 0..<count {
            drawing[unfinished] = active[i]
            unfinished += games[active[i]].hands[seat] >= split ? 1 : 0
        }
        while unfinished > 0 {
            let drawn = unfinished
            unfinished = 0
            for i in 0..<drawn {
                let game = drawing[i]
                var state = games[game].hands[seat]
                state = state == split ? games[game].splitHand(tables, seat)
                    : games[game].drawCard(tables, state)
                games[game].hands[seat] = state
                drawing[unfinished] = game
                unfinished += state >= hitBase ? 1 : 0
            }
        }
    }

    private mutating func playShoes(_ shoes: Int, _ maxRounds: Int) -> Int {
        var count = shoes, played = 0
        for i in 0..<count { active[i] = i }
        while count > 0 && played < maxRounds {
            played += count
            for i in 0..<count { games[active[i]].dealRound(tables) }
            for seat in 0..<players { finishHands(count, seat) }
            for i in 0..<count { games[active[i]].startDealer() }
            finishHands(count, players)
            var open = 0
            for i in 0..<count {
                let game = active[i]
                games[game].settle(tables)
                active[open] = game
                open += cards - games[game].used >= cutCards ? 1 : 0
            }
            count = open
        }
        return played
    }

    mutating func simulate(_ rounds: Int, _ initialSeed: UInt32) -> [Int] {
        let values: [UInt8] = [11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10]
        var original = Shoe(repeating: 0)
        for i in 0..<cards { original[cards - 1 - i] = values[i % 13] }
        let interval = rounds > 1000 ? rounds / 100 : 0
        var played = 0, nextProgress = interval, seed = initialSeed
        while played < rounds {
            let left = rounds - played
            let count = left >= gameCount * maxRoundsPerShoe ? gameCount : 1
            for i in 0..<count {
                games[i].shoe = original
                shuffle(&games[i].shoe, seed)
                seed &+= UInt32(cards - 1) &* seedStep
                games[i].used = 0
                games[i].runningCount = 0
            }
            played += playShoes(count, left)
            while interval > 0 && nextProgress <= played {
                fputs("\tProgress: \(nextProgress * 100 / rounds)%\r", stderr)
                nextProgress += interval
            }
        }
        return (0..<players).map { seat in games.indices.reduce(0) { $0 + games[$1].earnings[seat] } }
    }
}
