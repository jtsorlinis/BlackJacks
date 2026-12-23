import Darwin

struct CardPile {
    let mDecks: Int
    var mCards: [UnsafeMutablePointer<Card>]
    var mOriginalCards: [UnsafeMutablePointer<Card>]
    var state: UInt32

    init(_ decks: Int) {
        var cards: [UnsafeMutablePointer<Card>] = []
        cards.reserveCapacity(decks * 52)
        for _ in 0..<decks {
            cards.append(contentsOf: Deck().mCards)
        }
        mDecks = decks
        mOriginalCards = cards
        mCards = cards
        state = UInt32(truncatingIfNeeded: time(nil))

        refresh()
    }

    // From https://github.com/bryc/code/blob/master/jshash/PRNGs.md
    @inline(__always)
    private mutating func splitMix32() -> UInt32 {
        state &+= 0x9e3779b9
        var t = (state ^ (state >> 16)) &* 0x21f0aaad
        t = (t ^ (t >> 15)) &* 0x735a2d97
        return t ^ (t >> 15)
    }

    // Scale a 32-bit random number down to 0..s-1
    @inline(__always)
    private mutating func randRange(_ s: Int) -> Int {
        return Int((UInt64(splitMix32()) * UInt64(s)) >> 32)
    }

    mutating func shuffle() {
        for i in stride(from: mCards.count - 1, to: 0, by: -1) {
            let j = randRange(i + 1)
            mCards.swapAt(i, j)
        }
    }

    mutating func refresh() {
        mCards = mOriginalCards
    }
}
