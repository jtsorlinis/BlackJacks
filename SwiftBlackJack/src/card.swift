struct Card {
    let mRank: StaticString
    let mSuit: StaticString
    var mFaceDown = false
    let mCount: Int
    let mValue: Int
    let mIsAce: Bool
    let mRankId: UInt8

    init(_ rank: StaticString, _ suit: StaticString) {
        mRank = rank
        mSuit = suit
        mCount = Card.count(rank.description)
        mValue = Card.evaluate(rank.description)
        mIsAce = Card.isAce(rank.description)
        mRankId = rank.utf8Start.pointee
    }

    func print() -> String {
        mFaceDown ? "X" : mRank.description
    }

    private static func isAce(_ rank: String) -> Bool {
        rank == "A"
    }

    private static func evaluate(_ rank: String) -> Int {
        switch rank {
        case "J", "Q", "K": 10
        case "A": 11
        default: Int(rank)!
        }
    }

    private static func count(_ rank: String) -> Int {
        switch rank {
        case "10", "J", "Q", "K", "A": -1
        case "7", "8", "9": 0
        default: 1
        }
    }
}
