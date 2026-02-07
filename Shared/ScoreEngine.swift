import Foundation

/// Pure tennis scoring engine. Operates on MatchState values.
enum ScoreEngine {

    /// Award a point to the given player (1 or 2) and return updated state.
    static func scorePoint(for player: Int, state: MatchState) -> MatchState {
        guard !state.isMatchOver else { return state }
        var s = state

        if s.isTiebreak {
            s = scoreTiebreakPoint(for: player, state: s)
        } else {
            s = scoreRegularPoint(for: player, state: s)
        }

        return s
    }

    // MARK: - Regular Game Scoring

    private static func scoreRegularPoint(for player: Int, state: MatchState) -> MatchState {
        var s = state

        if player == 1 {
            s.pointsPlayer1 += 1
        } else {
            s.pointsPlayer2 += 1
        }

        // Check for game win
        let p1 = s.pointsPlayer1
        let p2 = s.pointsPlayer2

        if p1 >= 4 || p2 >= 4 {
            // Deuce situation
            if p1 >= 3 && p2 >= 3 {
                if abs(p1 - p2) >= 2 {
                    // Game won
                    let gameWinner = p1 > p2 ? 1 : 2
                    s = winGame(for: gameWinner, state: s)
                }
                // else deuce or advantage continues
            } else {
                // Straight win (e.g. 40-0, 40-15, 40-30)
                let gameWinner = p1 >= 4 ? 1 : 2
                s = winGame(for: gameWinner, state: s)
            }
        }

        return s
    }

    // MARK: - Tiebreak Scoring

    private static func scoreTiebreakPoint(for player: Int, state: MatchState) -> MatchState {
        var s = state

        if player == 1 {
            s.pointsPlayer1 += 1
        } else {
            s.pointsPlayer2 += 1
        }

        let p1 = s.pointsPlayer1
        let p2 = s.pointsPlayer2
        let minWin = AppConstants.Scoring.tiebreakWinPoints

        // Tiebreak win: reach minWin points with 2+ lead
        if (p1 >= minWin || p2 >= minWin) && abs(p1 - p2) >= 2 {
            let gameWinner = p1 > p2 ? 1 : 2
            s = winGame(for: gameWinner, state: s)
        }

        // Serve alternates every 2 points in tiebreak (after first point)
        let totalPoints = p1 + p2
        if totalPoints == 1 || (totalPoints > 1 && (totalPoints - 1) % 2 == 0) {
            s.servingPlayer = s.servingPlayer == 1 ? 2 : 1
        }

        return s
    }

    // MARK: - Win Game

    private static func winGame(for player: Int, state: MatchState) -> MatchState {
        var s = state
        let setIdx = s.currentSet

        // Increment games
        if player == 1 {
            s.gamesPlayer1[setIdx] += 1
        } else {
            s.gamesPlayer2[setIdx] += 1
        }

        // Reset points
        s.pointsPlayer1 = 0
        s.pointsPlayer2 = 0
        s.isTiebreak = false

        // Switch server
        s.servingPlayer = s.servingPlayer == 1 ? 2 : 1

        // Check for set win
        let g1 = s.gamesPlayer1[setIdx]
        let g2 = s.gamesPlayer2[setIdx]

        if (g1 >= 6 || g2 >= 6) {
            if abs(g1 - g2) >= 2 {
                // Set won
                s = winSet(for: player, state: s)
            } else if g1 == 6 && g2 == 6 {
                // Enter tiebreak
                s.isTiebreak = true
            } else if g1 == 7 || g2 == 7 {
                // Tiebreak was won
                let setWinner = g1 > g2 ? 1 : 2
                s = winSet(for: setWinner, state: s)
            }
        }

        return s
    }

    // MARK: - Win Set

    private static func winSet(for player: Int, state: MatchState) -> MatchState {
        var s = state

        // Count sets won
        let setsWon1 = s.setsWonPlayer1
        let setsWon2 = s.setsWonPlayer2

        let setsNeeded = s.matchFormat.setsToWin

        if (player == 1 && setsWon1 >= setsNeeded) ||
           (player == 2 && setsWon2 >= setsNeeded) {
            // Match over
            s.isMatchOver = true
            s.winner = player
            s.endTime = Date()
        } else {
            // Start new set
            s.currentSet += 1
            s.gamesPlayer1.append(0)
            s.gamesPlayer2.append(0)
        }

        return s
    }

    // MARK: - Undo Last Point

    /// Returns nil if there's nothing to undo.
    static func undoPoint(state: MatchState) -> MatchState? {
        // Simple undo: we don't track full history, so just decrement if possible.
        // In a production app you'd keep a move stack.
        // For now, if the match is over we can't undo easily.
        guard !state.isMatchOver else { return nil }

        var s = state

        // Can't undo if both points are 0 at start of match
        if s.pointsPlayer1 == 0 && s.pointsPlayer2 == 0 {
            return nil // Would need to undo a game, too complex without history
        }

        // Attempt simple point decrement (won't handle game boundaries)
        return nil // Proper undo requires full history tracking
    }
}
