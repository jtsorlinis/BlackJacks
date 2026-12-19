private let ranks: [StaticString] = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
private let suits: [StaticString] = ["Clubs", "Hearts", "Spades", "Diamonds"]

struct Deck {
    var mCards: [UnsafeMutablePointer<Card>]

    init() {
        mCards = Deck.generateDeck()
    }

    private static func generateDeck() -> [UnsafeMutablePointer<Card>] {
        var cards: [UnsafeMutablePointer<Card>] = []
        cards.reserveCapacity(52)
        for suit in suits {
            for rank in ranks {
                let card = UnsafeMutablePointer<Card>.allocate(capacity: 1)
                card.initialize(to: Card(rank, suit))
                cards.append(card)
            }
        }
        return cards
    }
}
