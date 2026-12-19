import Darwin

struct CardPile {
    let mDecks: Int
    var mCards: [UnsafeMutablePointer<Card>]
    var mOriginalCards: [UnsafeMutablePointer<Card>]
    var state: UInt64

    init(_ decks: Int) {
        var cards: [UnsafeMutablePointer<Card>] = []
        cards.reserveCapacity(decks * 52)
        for _ in 0..<decks {
            cards.append(contentsOf: Deck().mCards)
        }
        mDecks = decks
        mOriginalCards = cards
        mCards = cards
        state = UInt64(time(nil))

        refresh()
    }

    // From https://github.com/lemire/testingRNG
    @inline(__always)
    private mutating func wyRand() -> UInt64 {
        state &+= 0xa0761d6478bd642f
        let t = state.multipliedFullWidth(by: state ^ 0xe7037ed1a0b428db)
        return t.high ^ t.low
    }

    // use nearly divisionless technique found here https://github.com/lemire/FastShuffleExperiments
    @inline(__always)
    private mutating func randRange(_ s: Int) -> Int {
        let s = UInt64(s)
        var m = wyRand().multipliedFullWidth(by: s)
        if m.low < s {
            let thresh = (0 &- s) % s
            while m.low < thresh {
                m = wyRand().multipliedFullWidth(by: s)
            }
        }
        return Int(m.high)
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
