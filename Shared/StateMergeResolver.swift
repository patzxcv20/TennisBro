import Foundation

enum StateMergeResolver {
    static func shouldAccept(incoming: MatchState, over current: MatchState?) -> Bool {
        guard let current else { return true }

        if incoming.matchId != current.matchId {
            return true
        }

        if incoming.lastUpdatedAt != current.lastUpdatedAt {
            return incoming.lastUpdatedAt > current.lastUpdatedAt
        }

        if incoming.stateVersion != current.stateVersion {
            return incoming.stateVersion > current.stateVersion
        }

        return false
    }
}
