let standAll = 0, dealer = 1, ace = 11, ranks = 12
let rowSize = 16
let hiLo = [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1]

let bust = 0, natural = 1, doubledBust = 2, totalCount = 22, doubledOffset = totalCount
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

struct Tables {
    private(set) var opening = [Step](repeating: Step(0, 0), count: ranks * ranks * rowSize)
    private(set) var draw = [Step](repeating: Step(0, 0), count: ranks * stateCount * rowSize)
    private(set) var withoutSplit = [UInt8](repeating: 0, count: ranks * ranks)
    private(set) var payouts = [Int](repeating: 0, count: totalCount * scoreCount)

    init() {
        let hard = Strategies.arrayToMap(Strategies.stratHard)
        let soft = Strategies.arrayToMap(Strategies.stratSoft)
        let pairs = Strategies.arrayToMap(Strategies.stratSplit)

        func decide(_ upcard: Int, _ total: Int, _ isSoft: Bool, isOpening: Bool, pair: Int = 0) -> Int {
            if total > 21 { return bust }
            let handIndex = total + (isSoft ? totalCount : 0)
            if upcard == standAll { return total }
            if upcard == dealer { return total >= 17 ? total : hitBase + handIndex }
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

        for upcard in 0..<ranks {
            for first in 2...ace {
                let hand = upcard * ranks + first
                for second in 2...ace {
                    let (total, isSoft) = addCard(first, first == ace, second)
                    let state = decide(upcard, total, isSoft, isOpening: true, pair: first == second ? first : 0)
                    opening[hand * rowSize + second] = Step(state, hiLo[first] + hiLo[second])
                    if state == split && first != ace {
                        withoutSplit[hand] = UInt8(decide(upcard, total, isSoft, isOpening: true))
                    }
                }
            }
            for state in hitBase..<stateCount {
                let handIndex = (state - hitBase) % (2 * totalCount)
                for card in 2...ace {
                    let (total, isSoft) = addCard(handIndex % totalCount, handIndex >= totalCount, card)
                    let next = state < doubleDownBase ? decide(upcard, total, isSoft, isOpening: false)
                        : total > 21 ? doubledBust : doubledOffset + total
                    draw[(upcard * stateCount + state) * rowSize + card] = Step(next, hiLo[card])
                }
            }
        }

        for dealerTotal in 0..<totalCount {
            let row = dealerTotal * scoreCount
            for total in 0..<totalCount {
                let outcome = (total - dealerTotal).signum()
                payouts[row + total] = 2 * outcome
                payouts[row + doubledOffset + total] = 4 * outcome
            }
            payouts[row + bust] = -2
            payouts[row + natural] = 3
            payouts[row + doubledBust] = -4
        }
    }
}
