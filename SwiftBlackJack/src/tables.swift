let ace = 11, ranks = 12
let rowSize = 16
let hiLo = [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1]

let bust = 0, natural = 1, totalCount = 22, doubledOffset = totalCount
let scoreCount = 2 * totalCount
let split = scoreCount, hitBase = split + 1
let doubleDownBase = hitBase + 2 * totalCount, stateCount = doubleDownBase + 2 * totalCount

struct Step {
    let state: UInt8
    let countDelta: Int8

    init(_ state: Int, _ countDelta: Int) {
        self.state = UInt8(state)
        self.countDelta = Int8(countDelta)
    }
}

private func addCard(_ total: Int, _ soft: Bool, _ card: Int) -> (Int, Bool) {
    let value = card == ace && (soft || total >= 11) ? 1 : card
    let sum = total + value
    let isSoft = soft || value == ace
    return sum > 21 && isSoft ? (sum - 10, false) : (sum, isSoft)
}

struct Strategy {
    var opening = [Step](repeating: Step(0, 0), count: ranks * rowSize)
    var draw = [Step](repeating: Step(0, 0), count: stateCount * rowSize)
    var withoutSplit = [Int](repeating: 0, count: ranks)

    init(_ upcard: Int, hard: [Unicode.Scalar], soft: [Unicode.Scalar], pairs: [Unicode.Scalar]) {
        func decide(_ total: Int, _ isSoft: Bool, isOpening: Bool, pair: Int = 0) -> Int {
            if total > 21 { return bust }
            let handIndex = total + (isSoft ? totalCount : 0)
            if upcard == 0 { return total >= 17 ? total : hitBase + handIndex }
            if total == 21 { return isOpening ? natural : 21 }
            let action = pair != 0 && pair != 5 && pair != 10
                ? pairs[pair * ranks + upcard] : (isSoft ? soft : hard)[total * ranks + upcard]
            switch action {
            case "S": return total
            case "P": return split
            case "D" where isOpening: return doubleDownBase + handIndex
            case "D" where isSoft && total == 18: return 18
            default: return hitBase + handIndex
            }
        }

        for first in 2...ace {
            for second in 2...ace {
                let (total, isSoft) = addCard(first, first == ace, second)
                let state = decide(total, isSoft, isOpening: true, pair: first == second ? first : 0)
                opening[first * rowSize + second] = Step(state, hiLo[first] + hiLo[second])
                if state == split && first != ace {
                    withoutSplit[first] = decide(total, isSoft, isOpening: true)
                }
            }
        }
        for state in 0..<stateCount {
            for card in 2...ace {
                let index = state * rowSize + card
                if state < hitBase {
                    draw[index] = Step(state, 0)
                    continue
                }
                let handIndex = (state - hitBase) % (2 * totalCount)
                let (total, isSoft) = addCard(handIndex % totalCount, handIndex >= totalCount, card)
                let next = state >= doubleDownBase ? doubledOffset + (total > 21 ? bust : total)
                    : decide(total, isSoft, isOpening: false)
                draw[index] = Step(next, hiLo[card])
            }
        }
    }
}

struct Tables {
    let strategies: [Strategy]
    private(set) var payout = [Int](repeating: 0, count: totalCount * scoreCount)

    init() {
        let hard = Strategies.arrayToMap(Strategies.stratHard)
        let soft = Strategies.arrayToMap(Strategies.stratSoft)
        let pairs = Strategies.arrayToMap(Strategies.stratSplit)
        strategies = (0..<ranks).map { Strategy($0, hard: hard, soft: soft, pairs: pairs) }
        for dealerTotal in 0..<totalCount {
            for score in 0..<scoreCount {
                let total = score % totalCount, stake = score >= doubledOffset ? 4 : 2
                let outcome = total == bust ? -1 : (total - dealerTotal).signum()
                payout[dealerTotal * scoreCount + score] = score == natural ? 3 : outcome * stake
            }
        }
    }
}
