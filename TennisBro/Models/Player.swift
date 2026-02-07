import Foundation
import SwiftData

@Model
final class Player {
    var playerId: String
    var name: String
    var createdAt: Date

    init(name: String) {
        self.playerId = UUID().uuidString
        self.name = name
        self.createdAt = Date()
    }
}
