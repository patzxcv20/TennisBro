import Foundation

// MARK: - Match Configuration

enum MatchFormat: String, Codable, CaseIterable {
    case singleSet = "1 Set"
    case bestOf3 = "Best of 3"

    var setsToWin: Int {
        switch self {
        case .singleSet: return 1
        case .bestOf3: return 2
        }
    }
}

enum MatchType: String, Codable, CaseIterable {
    case singles = "Singles"
    case doubles = "Doubles"
}

// MARK: - Player Info

struct PlayerInfo: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var partnerName: String?

    init(id: String = UUID().uuidString, name: String, partnerName: String? = nil) {
        self.id = id
        self.name = name
        self.partnerName = partnerName
    }

    var displayName: String {
        if let partner = partnerName {
            return "\(name) / \(partner)"
        }
        return name
    }
}

// MARK: - Match State (Codable for sync)

struct MatchState: Codable, Equatable {
    var matchId: String
    var matchType: MatchType
    var matchFormat: MatchFormat
    var player1: PlayerInfo
    var player2: PlayerInfo
    var servingPlayer: Int // 1 or 2

    // Current score
    var pointsPlayer1: Int = 0
    var pointsPlayer2: Int = 0
    var gamesPlayer1: [Int] = [0] // games per set
    var gamesPlayer2: [Int] = [0]
    var currentSet: Int = 0
    var isMatchOver: Bool = false
    var winner: Int? = nil // 1 or 2
    var isTiebreak: Bool = false
    var lastScorer: Int? = nil
    var stateVersion: Int = 0

    // Timestamps
    var startTime: Date = Date()
    var endTime: Date?
    var lastUpdatedAt: Date = Date()

    // Fitness summary (from watch)
    var totalCalories: Double?
    var avgHeartRate: Double?
    var maxHeartRate: Double?

    init(
        matchType: MatchType,
        matchFormat: MatchFormat,
        player1: PlayerInfo,
        player2: PlayerInfo,
        servingPlayer: Int = 1
    ) {
        self.matchId = UUID().uuidString
        self.matchType = matchType
        self.matchFormat = matchFormat
        self.player1 = player1
        self.player2 = player2
        self.servingPlayer = servingPlayer
        self.lastUpdatedAt = self.startTime
    }

    // MARK: - Display Helpers

    var player1PointDisplay: String {
        if isTiebreak {
            return "\(pointsPlayer1)"
        }
        if pointsPlayer1 >= 3 && pointsPlayer2 >= 3 {
            if pointsPlayer1 == pointsPlayer2 { return "40" }
            if pointsPlayer1 > pointsPlayer2 { return "AD" }
            return "40"
        }
        return AppConstants.Scoring.pointNames[min(pointsPlayer1, 3)]
    }

    var player2PointDisplay: String {
        if isTiebreak {
            return "\(pointsPlayer2)"
        }
        if pointsPlayer1 >= 3 && pointsPlayer2 >= 3 {
            if pointsPlayer1 == pointsPlayer2 { return "40" }
            if pointsPlayer2 > pointsPlayer1 { return "AD" }
            return "40"
        }
        return AppConstants.Scoring.pointNames[min(pointsPlayer2, 3)]
    }

    var isDeuce: Bool {
        !isTiebreak && pointsPlayer1 >= 3 && pointsPlayer2 >= 3 && pointsPlayer1 == pointsPlayer2
    }

    var setsWonPlayer1: Int {
        var count = 0
        for i in 0..<gamesPlayer1.count {
            if didPlayerWinSet(player: 1, setIndex: i) { count += 1 }
        }
        return count
    }

    var setsWonPlayer2: Int {
        var count = 0
        for i in 0..<gamesPlayer2.count {
            if didPlayerWinSet(player: 2, setIndex: i) { count += 1 }
        }
        return count
    }

    func didPlayerWinSet(player: Int, setIndex: Int) -> Bool {
        guard setIndex < gamesPlayer1.count else { return false }
        let g1 = gamesPlayer1[setIndex]
        let g2 = gamesPlayer2[setIndex]
        if player == 1 {
            return (g1 >= 6 && g1 - g2 >= 2) || (g1 == 7 && g2 == 6)
        } else {
            return (g2 >= 6 && g2 - g1 >= 2) || (g2 == 7 && g1 == 6)
        }
    }

    var matchDuration: TimeInterval {
        let end = endTime ?? Date()
        return end.timeIntervalSince(startTime)
    }

    var matchDurationFormatted: String {
        let duration = matchDuration
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        let seconds = Int(duration) % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%02d:%02d", minutes, seconds)
    }

    func toData() -> Data? {
        try? JSONEncoder().encode(self)
    }

    static func fromData(_ data: Data) -> MatchState? {
        let decoder = JSONDecoder()
        if let state = try? decoder.decode(MatchState.self, from: data) {
            return state
        }
        if let legacy = try? decoder.decode(LegacyMatchState.self, from: data) {
            return legacy.toMatchState()
        }
        return nil
    }

    mutating func markUpdated() {
        stateVersion += 1
        lastUpdatedAt = Date()
    }
}

private extension MatchState {
    struct LegacyMatchState: Codable {
        var matchId: String
        var matchType: MatchType
        var matchFormat: MatchFormat
        var player1: PlayerInfo
        var player2: PlayerInfo
        var servingPlayer: Int
        var pointsPlayer1: Int
        var pointsPlayer2: Int
        var gamesPlayer1: [Int]
        var gamesPlayer2: [Int]
        var currentSet: Int
        var isMatchOver: Bool
        var winner: Int?
        var isTiebreak: Bool
        var lastScorer: Int?
        var stateVersion: Int
        var startTime: Date
        var endTime: Date?
        var totalCalories: Double?
        var avgHeartRate: Double?
        var maxHeartRate: Double?

        func toMatchState() -> MatchState {
            var state = MatchState(
                matchType: matchType,
                matchFormat: matchFormat,
                player1: player1,
                player2: player2,
                servingPlayer: servingPlayer
            )
            state.matchId = matchId
            state.pointsPlayer1 = pointsPlayer1
            state.pointsPlayer2 = pointsPlayer2
            state.gamesPlayer1 = gamesPlayer1
            state.gamesPlayer2 = gamesPlayer2
            state.currentSet = currentSet
            state.isMatchOver = isMatchOver
            state.winner = winner
            state.isTiebreak = isTiebreak
            state.lastScorer = lastScorer
            state.stateVersion = stateVersion
            state.startTime = startTime
            state.endTime = endTime
            state.lastUpdatedAt = endTime ?? startTime
            state.totalCalories = totalCalories
            state.avgHeartRate = avgHeartRate
            state.maxHeartRate = maxHeartRate
            return state
        }
    }
}
