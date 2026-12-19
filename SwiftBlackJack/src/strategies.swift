enum Strategies {
    static let stratHard: [[String]] = [
        ["0", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11"],
        ["2", "H", "H", "H", "H", "H", "H", "H", "H", "H", "H"],
        ["3", "H", "H", "H", "H", "H", "H", "H", "H", "H", "H"],
        ["4", "H", "H", "H", "H", "H", "H", "H", "H", "H", "H"],
        ["5", "H", "H", "H", "H", "H", "H", "H", "H", "H", "H"],
        ["6", "H", "H", "H", "H", "H", "H", "H", "H", "H", "H"],
        ["7", "H", "H", "H", "H", "H", "H", "H", "H", "H", "H"],
        ["8", "H", "H", "H", "H", "H", "H", "H", "H", "H", "H"],
        ["9", "H", "D", "D", "D", "D", "H", "H", "H", "H", "H"],
        ["10", "D", "D", "D", "D", "D", "D", "D", "D", "H", "H"],
        ["11", "D", "D", "D", "D", "D", "D", "D", "D", "D", "H"],
        ["12", "H", "H", "S", "S", "S", "H", "H", "H", "H", "H"],
        ["13", "S", "S", "S", "S", "S", "H", "H", "H", "H", "H"],
        ["14", "S", "S", "S", "S", "S", "H", "H", "H", "H", "H"],
        ["15", "S", "S", "S", "S", "S", "H", "H", "H", "H", "H"],
        ["16", "S", "S", "S", "S", "S", "H", "H", "H", "H", "H"],
        ["17", "S", "S", "S", "S", "S", "S", "S", "S", "S", "S"],
        ["18", "S", "S", "S", "S", "S", "S", "S", "S", "S", "S"],
        ["19", "S", "S", "S", "S", "S", "S", "S", "S", "S", "S"],
        ["20", "S", "S", "S", "S", "S", "S", "S", "S", "S", "S"],
        ["21", "S", "S", "S", "S", "S", "S", "S", "S", "S", "S"],
    ]

    static let stratSoft: [[String]] = [
        ["0", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11"],
        ["13", "H", "H", "H", "D", "D", "H", "H", "H", "H", "H"],
        ["14", "H", "H", "H", "D", "D", "H", "H", "H", "H", "H"],
        ["15", "H", "H", "D", "D", "D", "H", "H", "H", "H", "H"],
        ["16", "H", "H", "D", "D", "D", "H", "H", "H", "H", "H"],
        ["17", "H", "D", "D", "D", "D", "H", "H", "H", "H", "H"],
        ["18", "S", "D", "D", "D", "D", "S", "S", "H", "H", "H"],
        ["19", "S", "S", "S", "S", "S", "S", "S", "S", "S", "S"],
        ["20", "S", "S", "S", "S", "S", "S", "S", "S", "S", "S"],
        ["21", "S", "S", "S", "S", "S", "S", "S", "S", "S", "S"],
    ]

    static let stratSplit: [[String]] = [
        ["0", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11"],
        ["2", "P", "P", "P", "P", "P", "P", "H", "H", "H", "H"],
        ["3", "P", "P", "P", "P", "P", "P", "H", "H", "H", "H"],
        ["4", "H", "H", "H", "P", "P", "H", "H", "H", "H", "H"],
        ["6", "P", "P", "P", "P", "P", "H", "H", "H", "H", "H"],
        ["7", "P", "P", "P", "P", "P", "P", "H", "H", "H", "H"],
        ["8", "P", "P", "P", "P", "P", "P", "P", "P", "P", "P"],
        ["9", "P", "P", "P", "P", "P", "S", "P", "P", "S", "S"],
        ["11", "P", "P", "P", "P", "P", "P", "P", "P", "P", "P"],
    ]

    static func getAction(_ playerVal: Int, _ dealerVal: Int, _ strategy: [Unicode.Scalar]) -> Unicode.Scalar {
        strategy[playerVal * 12 + dealerVal]
    }

    static func arrayToMap(_ array: [[String]]) -> [Unicode.Scalar] {
        var temp = [Unicode.Scalar](repeating: " ", count: 300)
        for row in array.indices {
            for col in array[0].indices {
                let playerVal = Int(array[row][0])!
                let dealerVal = Int(array[0][col])!
                temp[playerVal * 12 + dealerVal] = array[row][col].unicodeScalars.first!
            }
        }
        return temp
    }
}
