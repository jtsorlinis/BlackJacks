struct Dealer {
    var mValue = 0
    var mAces = 0
    var mIsSoft = false
    var mHand: [UnsafeMutablePointer<Card>] = []
    let mPlayerNum = "D"
    var mHide = true

    init() {
        mHand.reserveCapacity(5)
    }

    func upCard() -> Int {
        mHand[0].pointee.mValue
    }

    mutating func resetHand() {
        mHand.removeAll(keepingCapacity: true)
        mValue = 0
        mAces = 0
        mIsSoft = false
        mHide = true
    }

    func print() -> String {
        var output = "Player \(mPlayerNum): "
        for card in mHand.indices {
            if card == 1 && mHide {
                output += "X"
            } else {
                output += mHand[card].pointee.print()
            }
            output += " "
        }
        output += String(repeating: "  ", count: max(0, 5 - mHand.count))
        output += "\tScore: \(mValue)"
        output += mValue > 21 ? " (Bust) " : "        "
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
