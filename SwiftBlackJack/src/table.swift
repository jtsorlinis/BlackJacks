import Darwin

let verbose = false

struct Table {
    let mBetSize: Int
    var mPlayers: [Player]
    let mNumOfDecks: Int
    var mCardPile: CardPile
    let mMinCards: Int
    var mDealer = Dealer()
    var mCurrentPlayer = 0
    var mCasinoEarnings = 0.0
    var mRunningCount = 0
    var mTrueCount = 0
    let mStratHard = Strategies.arrayToMap(Strategies.stratHard)
    let mStratSoft = Strategies.arrayToMap(Strategies.stratSoft)
    let mStratSplit = Strategies.arrayToMap(Strategies.stratSplit)

    init(_ numPlayers: Int, _ numDecks: Int, _ betSize: Int, _ minCards: Int) {
        mBetSize = betSize
        mPlayers = Table.fill(numPlayers, betSize)
        mNumOfDecks = numDecks
        mCardPile = CardPile(numDecks)
        mMinCards = minCards
    }

    private static func fill(_ numPlayers: Int, _ betSize: Int) -> [Player] {
        var temp: [Player] = []
        temp.reserveCapacity(numPlayers * 3)
        for i in 0..<numPlayers {
            temp.append(Player(String(i + 1), betSize))
        }
        return temp
    }

    private mutating func dealRound() {
        var runningCount = mRunningCount
        for i in mPlayers.indices {
            let card = mCardPile.mCards.removeLast()
            runningCount += card.pointee.mCount
            mPlayers[i].mHand.append(card)
        }
        mRunningCount = runningCount
        mCurrentPlayer = 0
    }

    private mutating func evaluateAll() {
        for i in mPlayers.indices {
            mPlayers[i].evaluate()
        }
    }

    mutating func startRound() {
        updateCount()
        if verbose {
            print("\(mCardPile.mCards.count) cards left")
            print("Running count is: \(mRunningCount)\tTrue count is: \(mTrueCount)")
        }
        getNewCards()
        preDeal()
        dealRound()
        dealDealer(false)
        dealRound()
        dealDealer(true)
        evaluateAll()
        mCurrentPlayer = 0
        if checkDealerNatural() {
            finishRound()
        } else {
            checkPlayerNatural()
            if verbose {
                printTable()
            }
            autoPlay()
        }
    }

    private mutating func deal() {
        let card = mCardPile.mCards.removeLast()
        mRunningCount += card.pointee.mCount
        mPlayers[mCurrentPlayer].mHand.append(card)
    }

    private mutating func preDeal() {
        mCurrentPlayer = 0
        while mCurrentPlayer < mPlayers.count {
            selectBet()
            mCurrentPlayer += 1
        }
        mCurrentPlayer = 0
    }

    private mutating func selectBet() {
        if mTrueCount >= 2 {
            mPlayers[mCurrentPlayer].mInitialBet = mBetSize * (mTrueCount - 1)
        }
    }

    private mutating func dealDealer(_ faceDown: Bool) {
        let card = mCardPile.mCards.removeLast()
        if !faceDown {
            mRunningCount += card.pointee.mCount
        }
        mDealer.mHand.append(card)
    }

    private mutating func getNewCards() {
        if mCardPile.mCards.count < mMinCards {
            mCardPile.refresh()
            mCardPile.shuffle()
            mTrueCount = 0
            mRunningCount = 0
            if verbose {
                print("Got \(mNumOfDecks) new decks as number of cards left is below \(mMinCards)")
            }
        }
    }

    @inline(__always)
    mutating func clear() {
        for player in mPlayers.indices.reversed() {
            if mPlayers[player].mIsSplitHand {
                mPlayers[player - 1].mEarnings += mPlayers[player].mEarnings
                mPlayers.remove(at: player)
            } else {
                mPlayers[player].resetHand()
            }
        }
        mDealer.resetHand()
        mCurrentPlayer = 0
    }

    private mutating func updateCount() {
        if mCardPile.mCards.count > 51 {
            mTrueCount = mRunningCount * 52 / mCardPile.mCards.count
        }
    }

    @inline(__always)
    private mutating func hit() {
        deal()
        mPlayers[mCurrentPlayer].evaluate()
        if verbose {
            print("Player \(mPlayers[mCurrentPlayer].mPlayerNum) hits")
        }
    }

    private mutating func stand() {
        if verbose && mPlayers[mCurrentPlayer].mValue <= 21 {
            print("Player \(mPlayers[mCurrentPlayer].mPlayerNum) stands")
            printTable()
        }
        mPlayers[mCurrentPlayer].mIsDone = true
    }

    private mutating func split() {
        mPlayers[mCurrentPlayer].recordSplit()
        var splitPlayer = Player(
            split: mPlayers[mCurrentPlayer].mPlayerNum + "S",
            mPlayers[mCurrentPlayer].mInitialBet,
            mPlayers[mCurrentPlayer].mOriginalBet,
            mPlayers[mCurrentPlayer].mSplitCount
        )
        splitPlayer.mHand.append(mPlayers[mCurrentPlayer].mHand.removeLast())
        mPlayers.insert(splitPlayer, at: mCurrentPlayer + 1)
        mPlayers[mCurrentPlayer].evaluate()
        mPlayers[mCurrentPlayer + 1].evaluate()
        if verbose {
            print("Player \(mPlayers[mCurrentPlayer].mPlayerNum) splits")
        }
    }

    private mutating func splitAces() {
        if verbose {
            print("Player \(mPlayers[mCurrentPlayer].mPlayerNum) splits aces")
        }
        mPlayers[mCurrentPlayer].recordSplit()
        var splitPlayer = Player(
            split: mPlayers[mCurrentPlayer].mPlayerNum + "S",
            mPlayers[mCurrentPlayer].mInitialBet,
            mPlayers[mCurrentPlayer].mOriginalBet,
            mPlayers[mCurrentPlayer].mSplitCount
        )
        splitPlayer.mHand.append(mPlayers[mCurrentPlayer].mHand.removeLast())
        mPlayers.insert(splitPlayer, at: mCurrentPlayer + 1)
        deal()
        mPlayers[mCurrentPlayer].evaluate()
        stand()
        mCurrentPlayer += 1
        deal()
        mPlayers[mCurrentPlayer].evaluate()
        stand()
        if verbose {
            printTable()
        }
    }

    private mutating func doubleBet() {
        if mPlayers[mCurrentPlayer].mBetMult < 1.1 && mPlayers[mCurrentPlayer].mHand.count == 2 {
            mPlayers[mCurrentPlayer].doubleBet()
            if verbose {
                print("Player \(mPlayers[mCurrentPlayer].mPlayerNum) doubles")
            }
            hit()
            stand()
        } else if mPlayers[mCurrentPlayer].mIsSoft && mPlayers[mCurrentPlayer].mValue == 18 {
            stand()
        } else {
            hit()
        }
    }

    private mutating func autoPlay() {
        let dealerUp = mDealer.upCard()
        while mCurrentPlayer < mPlayers.count {
            while !mPlayers[mCurrentPlayer].mIsDone {
                if mPlayers[mCurrentPlayer].mHand.count == 1 {
                    if verbose {
                        print("Player \(mPlayers[mCurrentPlayer].mPlayerNum) gets 2nd card after splitting")
                    }
                    deal()
                    mPlayers[mCurrentPlayer].evaluate()
                }
                let playerValue = mPlayers[mCurrentPlayer].mValue
                if playerValue < 21 {
                    let splitPlayerVal = mPlayers[mCurrentPlayer].canSplit()
                    if splitPlayerVal == 11 {
                        splitAces()
                    } else if splitPlayerVal != 0 && splitPlayerVal != 5 && splitPlayerVal != 10 {
                        action(Strategies.getAction(splitPlayerVal, dealerUp, mStratSplit))
                    } else if mPlayers[mCurrentPlayer].mIsSoft {
                        action(Strategies.getAction(playerValue, dealerUp, mStratSoft))
                    } else {
                        action(Strategies.getAction(playerValue, dealerUp, mStratHard))
                    }
                } else {
                    stand()
                }
            }
            mCurrentPlayer += 1
        }
        mCurrentPlayer = 0
        dealerPlay()
    }

    @inline(__always)
    private mutating func action(_ action: Unicode.Scalar) {
        switch action {
        case "H": hit()
        case "S": stand()
        case "D": doubleBet()
        case "P": split()
        default:
            print("No Action found")
            exit(1)
        }
    }

    private mutating func dealerPlay() {
        var allSettled = true
        for player in mPlayers.indices {
            if mPlayers[player].mValue < 22 && !mPlayers[player].mHasNatural {
                allSettled = false
                break
            }
        }
        mDealer.mHide = false
        mRunningCount += mDealer.mHand[1].pointee.mCount
        if verbose {
            print("Dealer's turn")
            printTable()
        }
        if allSettled {
            if verbose {
                print("Dealer does not draw because all player hands are settled")
            }
        } else {
            while mDealer.mValue < 17 {
                dealDealer(false)
                mDealer.evaluate()
                if verbose {
                    print("Dealer hits")
                    printTable()
                }
            }
        }
        finishRound()
    }

    private mutating func checkPlayerNatural() {
        for player in mPlayers.indices {
            if mPlayers[player].mValue == 21 && mPlayers[player].mHand.count == 2 && !mPlayers[player].hasSplit() {
                mPlayers[player].mHasNatural = true
            }
        }
    }

    private mutating func checkDealerNatural() -> Bool {
        mDealer.evaluate()
        if mDealer.mValue == 21 {
            mDealer.mHide = false
            mRunningCount += mDealer.mHand[1].pointee.mCount
            if verbose {
                printTable()
                print("Dealer has a natural 21")
            }
            return true
        }
        return false
    }

    func checkEarnings() {
        var check = 0.0
        for player in mPlayers.indices {
            check += mPlayers[player].mEarnings
        }
        if check + mCasinoEarnings != 0 {
            print("Earnings dont match! Player total: \(check), Casino total: \(mCasinoEarnings)")
            exit(1)
        }
    }

    private mutating func finishRound() {
        if verbose {
            print("Scoring round")
        }
        var casinoEarnings = mCasinoEarnings
        for player in mPlayers.indices {
            let mult: Double
            if mPlayers[player].mHasNatural {
                if verbose {
                    print("Player \(mPlayers[player].mPlayerNum) Wins \(Int(1.5 * mPlayers[player].mBetMult * Double(mPlayers[player].mInitialBet))) with a natural 21")
                }
                mult = 1.5
            } else if mPlayers[player].mValue > 21 {
                if verbose {
                    print("Player \(mPlayers[player].mPlayerNum) Busts and Loses \(Int(mPlayers[player].mBetMult * Double(mPlayers[player].mInitialBet)))")
                }
                mult = -1
            } else if mDealer.mValue > 21 || mPlayers[player].mValue > mDealer.mValue {
                if verbose {
                    print("Player \(mPlayers[player].mPlayerNum) Wins \(Int(mPlayers[player].mBetMult * Double(mPlayers[player].mInitialBet)))")
                }
                mult = 1
            } else if mPlayers[player].mValue == mDealer.mValue {
                if verbose {
                    print("Player \(mPlayers[player].mPlayerNum) Draws")
                }
                mult = 0
            } else {
                if verbose {
                    print("Player \(mPlayers[player].mPlayerNum) Loses \(Int(mPlayers[player].mBetMult * Double(mPlayers[player].mInitialBet)))")
                }
                mult = -1
            }
            casinoEarnings += mPlayers[player].settle(mult)
        }
        mCasinoEarnings = casinoEarnings
        if verbose {
            for player in mPlayers where !player.mIsSplitHand {
                print("Player \(player.mPlayerNum) Earnings: \(Int(player.mEarnings))")
            }
            print()
        }
        clear()
    }

    private func printTable() {
        for player in mPlayers {
            print(player.print())
        }
        print(mDealer.print())
        print()
    }
}
