import Foundation

/// High-level convenience wrapper around ScoreEngine for the iOS app.
struct TennisScoring {

    /// Create a new match state from configuration.
    static func newMatch(
        type: MatchType,
        format: MatchFormat,
        player1: PlayerInfo,
        player2: PlayerInfo,
        servingFirst: Int = 1
    ) -> MatchState {
        MatchState(
            matchType: type,
            matchFormat: format,
            player1: player1,
            player2: player2,
            servingPlayer: servingFirst
        )
    }

    /// Score summary string, e.g. "6-4, 3-6, 7-5"
    static func scoreSummary(for state: MatchState) -> String {
        var parts: [String] = []
        for i in 0..<state.gamesPlayer1.count {
            let g1 = state.gamesPlayer1[i]
            let g2 = state.gamesPlayer2[i]
            parts.append("\(g1)-\(g2)")
        }
        return parts.joined(separator: ", ")
    }
}
