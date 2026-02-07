import Foundation

// MARK: - Match Configuration

enum MatchFormat: String, Codable, CaseIterable {
    case bestOf3 = "Best of 3"
    case bestOf5 = "Best of 5"

    var setsToWin: Int {
        switch self {
        case .bestOf3: return 2
        case .bestOf5: return 3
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

    // Timestamps
    var startTime: Date = Date()
    var endTime: Date?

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
        try? JSONDecoder().decode(MatchState.self, from: data)
    }
}

// MARK: - Rally State

struct RallyState: Codable, Equatable {
    var sessionId: String = UUID().uuidString
    var rallyCount: Int = 0
    var bestRally: Int = 0
    var isActive: Bool = false
    var startTime: Date?
    var totalRallies: Int = 0
    var player1Name: String = "Player 1"
    var player2Name: String = "Player 2"

    var durationFormatted: String {
        guard let start = startTime else { return "00:00" }
        let duration = Date().timeIntervalSince(start)
        let minutes = Int(duration) / 60
        let seconds = Int(duration) % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    func toData() -> Data? {
        try? JSONEncoder().encode(self)
    }

    static func fromData(_ data: Data) -> RallyState? {
        try? JSONDecoder().decode(RallyState.self, from: data)
    }
}
