import Foundation
import SwiftData

@Model
final class RallySession {
    var sessionId: String
    var player1Name: String
    var player2Name: String
    var bestRally: Int
    var totalRallies: Int
    var date: Date
    var duration: TimeInterval

    init(from state: RallyState, duration: TimeInterval) {
        self.sessionId = state.sessionId
        self.player1Name = state.player1Name
        self.player2Name = state.player2Name
        self.bestRally = state.bestRally
        self.totalRallies = state.totalRallies
        self.date = Date()
        self.duration = duration
    }
}
