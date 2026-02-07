import Foundation
import SwiftData

@Model
final class Match {
    var matchId: String
    var matchType: String // "Singles" or "Doubles"
    var matchFormat: String // "Best of 3" or "Best of 5"
    var player1Name: String
    var player2Name: String
    var player1Partner: String?
    var player2Partner: String?

    // Final score stored as JSON
    var gamesPlayer1JSON: Data?
    var gamesPlayer2JSON: Data?
    var setsWonPlayer1: Int
    var setsWonPlayer2: Int
    var winner: Int // 1 or 2

    // Fitness
    var totalCalories: Double?
    var avgHeartRate: Double?
    var maxHeartRate: Double?

    // Timestamps
    var startTime: Date
    var endTime: Date
    var duration: TimeInterval

    init(from state: MatchState) {
        self.matchId = state.matchId
        self.matchType = state.matchType.rawValue
        self.matchFormat = state.matchFormat.rawValue
        self.player1Name = state.player1.name
        self.player2Name = state.player2.name
        self.player1Partner = state.player1.partnerName
        self.player2Partner = state.player2.partnerName
        self.gamesPlayer1JSON = try? JSONEncoder().encode(state.gamesPlayer1)
        self.gamesPlayer2JSON = try? JSONEncoder().encode(state.gamesPlayer2)
        self.setsWonPlayer1 = state.setsWonPlayer1
        self.setsWonPlayer2 = state.setsWonPlayer2
        self.winner = state.winner ?? 0
        self.totalCalories = state.totalCalories
        self.avgHeartRate = state.avgHeartRate
        self.maxHeartRate = state.maxHeartRate
        self.startTime = state.startTime
        self.endTime = state.endTime ?? Date()
        self.duration = state.matchDuration
    }

    var gamesPlayer1: [Int] {
        guard let data = gamesPlayer1JSON else { return [] }
        return (try? JSONDecoder().decode([Int].self, from: data)) ?? []
    }

    var gamesPlayer2: [Int] {
        guard let data = gamesPlayer2JSON else { return [] }
        return (try? JSONDecoder().decode([Int].self, from: data)) ?? []
    }

    var durationFormatted: String {
        let hours = Int(duration) / 3600
        let minutes = (Int(duration) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }

    var player1Display: String {
        if let partner = player1Partner {
            return "\(player1Name) / \(partner)"
        }
        return player1Name
    }

    var player2Display: String {
        if let partner = player2Partner {
            return "\(player2Name) / \(partner)"
        }
        return player2Name
    }
}
