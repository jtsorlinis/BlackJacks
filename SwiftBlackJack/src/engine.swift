let bet = 10
private let players = 5, maxHands = 4, cards = 8 * 52, cut = 52
private let ace = 11, ranks = 12
private let rowSize = 16 // Pad card lookup rows to a power of two.
private let hiLo = [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1]

// Finished hands are scores, optionally offset by doubled. A drawing hand
// encodes its total and a soft ace in the range above hit or doubleDown.
private let bust = 0, natural = 1, totals = 22, doubled = totals
private let split = 2 * totals, hit = split + 1
private let doubleDown = hit + 2 * totals, states = doubleDown + 2 * totals

private struct Step {
    let state: UInt8
    let count: Int8

    init(_ state: Int, _ count: Int) {
        self.state = UInt8(state)
        self.count = Int8(count)
    }
}

private func addCard(_ total: Int, _ soft: Bool, _ card: Int) -> (Int, Bool) {
    let value = card == ace && (soft || total >= 11) ? 1 : card
    let sum = total + value
    let isSoft = soft || value == ace
    return sum > 21 && isSoft ? (sum - 10, false) : (sum, isSoft)
}

private struct Strategy {
    var open = [Step](repeating: Step(0, 0), count: ranks * rowSize)
    var draw = [Step](repeating: Step(0, 0), count: states * rowSize)
    var noSplit = [Int](repeating: 0, count: ranks)

    init(_ up: Int, hard: [Unicode.Scalar], soft: [Unicode.Scalar], pairs: [Unicode.Scalar]) {
        func decide(_ total: Int, _ isSoft: Bool, initial: Bool, pair: Int = 0) -> Int {
            if total > 21 { return bust }
            let hand = total + (isSoft ? totals : 0)
            if up == 0 { return total >= 17 ? total : hit + hand }
            if total == 21 { return initial ? natural : 21 }
            let action = pair != 0 && pair != 5 && pair != 10
                ? pairs[pair * ranks + up] : (isSoft ? soft : hard)[total * ranks + up]
            switch action {
            case "S": return total
            case "P": return split
            case "D" where initial: return doubleDown + hand
            case "D" where isSoft && total == 18: return 18
            default: return hit + hand
            }
        }

        for a in 2...ace {
            for b in 2...ace {
                let (total, isSoft) = addCard(a, a == ace, b)
                let state = decide(total, isSoft, initial: true, pair: a == b ? a : 0)
                open[a * rowSize + b] = Step(state, hiLo[a] + hiLo[b])
                if state == split && a != ace {
                    noSplit[a] = decide(total, isSoft, initial: true)
                }
            }
        }
        for state in 0..<states {
            for card in 2...ace {
                let index = state * rowSize + card
                if state < hit {
                    draw[index] = Step(state, 0)
                    continue
                }
                let hand = (state - hit) % (2 * totals)
                let (total, isSoft) = addCard(hand % totals, hand >= totals, card)
                let next = state >= doubleDown ? doubled + (total > 21 ? bust : total)
                    : decide(total, isSoft, initial: false)
                draw[index] = Step(next, hiLo[card])
            }
        }
    }
}

struct Engine {
    // Busts (including doubled busts) and naturals are settled before dealer draws.
    private let needsDealer = (0..<split).map { $0 > natural && $0 != doubled ? 1 : 0 }
    private let strategies: [Strategy]
    private var payout = [Int](repeating: 0, count: totals * split)

    // The first hand belongs to its seat. Only split hands need an explicit owner.
    private typealias Seats = InlineArray<5, Int>
    private typealias Extras = InlineArray<15, (seat: Int, score: Int)>
    private typealias Shoe = InlineArray<417, UInt8> // Eight decks and a peek slot.

    private var original = Shoe(repeating: 10)
    private var shoe = Shoe(repeating: 10)
    private var used = 0, count = 0
    private var extras = Extras(repeating: (0, 0))
    private var extraCount = 0

    init() {
        precondition(shoe.count == cards + 1)
        precondition(extras.count == players * (maxHands - 1))
        let hard = Strategies.arrayToMap(Strategies.stratHard)
        let soft = Strategies.arrayToMap(Strategies.stratSoft)
        let pairs = Strategies.arrayToMap(Strategies.stratSplit)
        strategies = (0..<ranks).map { Strategy($0, hard: hard, soft: soft, pairs: pairs) }
        for d in 0..<totals {
            for p in 0..<split {
                let total = p % totals, stake = p >= doubled ? 4 : 2
                let outcome = total == bust ? -1 : (total - d).signum()
                payout[d * split + p] = p == natural ? 3 : outcome * stake
            }
        }
        let values: [UInt8] = [11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10]
        for i in 0..<cards { original[cards - 1 - i] = values[i % 13] }
    }

    private mutating func shuffle(_ seed: inout UInt64) {
        used = 0
        count = 0
        shoe = original
        // Generate a few indices together, then swap in Fisher-Yates order.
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
        // Wyrand with unbiased multiply-high range reduction.
        while true {
            seed &+= 0xa0761d6478bd642f
            let x = seed.multipliedFullWidth(by: seed ^ 0xe7037ed1a0b428db)
            let m = (x.high ^ x.low).multipliedFullWidth(by: n)
            if m.low >= n || m.low >= (0 &- n) % n { return Int(m.high) }
        }
    }

    @inline(__always)
    private mutating func take() -> Int {
        precondition(used < cards, "Shoe exhausted")
        let card = shoe[used]
        used += 1
        return Int(card)
    }

    @inline(__always)
    private mutating func finish(_ s: Strategy, _ state: Int) -> Int {
        var score = state
        while score >= hit {
            let next = s.draw[score * rowSize + take()]
            count += Int(next.count)
            score = Int(next.state)
        }
        return score
    }

    private mutating func splitHand(_ s: Strategy, _ rank: Int, _ seat: Int) -> Int {
        var totalHands = 2, finished = 0, first = 0
        while finished < totalHands {
            let card = take()
            count += hiLo[card]
            var state = Int(s.open[rank * rowSize + card].state)
            if rank == ace {
                state = card == ace ? 12 : ace + card
            } else if state == split {
                if totalHands < maxHands {
                    totalHands += 1
                    continue
                }
                state = s.noSplit[rank]
            }
            let score = finish(s, state)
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
        let halfBet = bet / 2 * max(1, count * 52 / (cards - used) - 1)
        let start = used
        used += 2 * (players + 1)
        let up = Int(shoe[start + players])
        let dealer = strategies[0], s = strategies[up]
        let house = dealer.open[up * rowSize + Int(shoe[used - 1])]
        count += Int(house.count)

        @inline(__always) func opening(_ rank: Int, _ seat: Int) -> Step {
            s.open[rank * rowSize + Int(shoe[start + seat + players + 1])]
        }

        if house.state == 21 {
            for i in 0..<players {
                let open = opening(Int(shoe[start + i]), i)
                count += Int(open.count)
                if open.state != natural { earnings[i] -= 2 * halfBet }
            }
            return
        }
        extraCount = 0
        var active = 0

        @inline(__always) func playSeat(_ i: Int) -> Int {
            let rank = Int(shoe[start + i])
            let open = opening(rank, i)
            let next = s.draw[Int(open.state) * rowSize + Int(shoe[used])]
            used += open.state >= hit ? 1 : 0
            precondition(used <= cards, "Shoe exhausted")
            count += Int(open.count) + Int(next.count)
            var state = Int(next.state)
            if state >= split {
                state = state == split ? splitHand(s, rank, i) : finish(s, state)
            }
            active |= needsDealer[state]
            return state
        }

        // The five seats draw in order from the same shoe.
        let scores: Seats = [playSeat(0), playSeat(1), playSeat(2), playSeat(3), playSeat(4)]
        for i in 0..<extraCount {
            active |= needsDealer[extras[i].score]
        }
        let row = (active != 0 ? finish(dealer, Int(house.state)) : bust) * split
        for i in 0..<players {
            earnings[i] += payout[row + scores[i]] * halfBet
        }
        for i in 0..<extraCount {
            let hand = extras[i]
            earnings[hand.seat] += payout[row + hand.score] * halfBet
        }
    }

    mutating func simulate(_ rounds: Int, _ initialSeed: UInt64) -> [Int] {
        var remaining = rounds, seed = initialSeed
        var earnings = Seats(repeating: 0)
        precondition(earnings.count == players)
        while remaining > 0 {
            shuffle(&seed)
            while remaining > 0 && cards - used >= cut {
                playRound(&earnings)
                remaining -= 1
            }
        }
        return earnings.indices.map { earnings[$0] }
    }
}
