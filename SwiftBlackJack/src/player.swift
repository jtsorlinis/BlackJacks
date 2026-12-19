private let maxHands = 4

final class SplitCount {
    var count = 0
}

struct Player {
    var mValue = 0
    var mEarnings = 0.0
    var mAces = 0
    var mIsSoft = false
    let mSplitCount: SplitCount
    let mIsSplitHand: Bool
    var mIsDone = false
    var mBetMult = 1.0
    var mHasNatural = false
    var mInitialBet: Int
    let mOriginalBet: Int
    var mHand: [UnsafeMutablePointer<Card>] = []
    let mPlayerNum: String

    init(_ playerNum: String, _ betSize: Int) {
        mSplitCount = SplitCount()
        mIsSplitHand = false
        mInitialBet = betSize
        mOriginalBet = betSize
        mPlayerNum = playerNum
        mHand.reserveCapacity(5)
    }

    init(split playerNum: String, _ initialBet: Int, _ originalBet: Int, _ splitCount: SplitCount) {
        mSplitCount = splitCount
        mIsSplitHand = true
        mInitialBet = initialBet
        mOriginalBet = originalBet
        mPlayerNum = playerNum
        mHand.reserveCapacity(5)
    }

    mutating func doubleBet() {
        mBetMult = 2
    }

    mutating func resetHand() {
        mHand.removeAll(keepingCapacity: true)
        mValue = 0
        mAces = 0
        mIsSoft = false
        mSplitCount.count = 0
        mIsDone = false
        mBetMult = 1
        mHasNatural = false
        mInitialBet = mOriginalBet
    }

    func recordSplit() {
        mSplitCount.count += 1
    }

    func hasSplit() -> Bool {
        mSplitCount.count > 0
    }

    func canSplit() -> Int {
        if mHand.count == 2 && mHand[0].pointee.mRankId == mHand[1].pointee.mRankId && mSplitCount.count < maxHands - 1 {
            return mHand[0].pointee.mValue
        }
        return 0
    }

    mutating func settle(_ mult: Double) -> Double {
        let x = Double(mInitialBet) * mBetMult * mult
        mEarnings += x
        return -x
    }

    func print() -> String {
        var output = "Player \(mPlayerNum): "
        for card in mHand {
            output += card.pointee.print() + " "
        }
        output += String(repeating: "  ", count: max(0, 5 - mHand.count))
        output += "\tScore: \(mValue)"
        output += mValue > 21 ? " (Bust) " : "        "
        output += "\tBet: \(Int(Double(mInitialBet) * mBetMult))"
        return output
    }

    mutating func evaluate() {
        var value = 0
        var aces = 0
        for card in mHand {
            value += card.pointee.mValue
            aces += card.pointee.mIsAce ? 1 : 0
        }

        while value > 21 && aces > 0 {
            value -= 10
            aces -= 1
        }

        mValue = value
        mAces = aces
        mIsSoft = aces > 0
    }
}
