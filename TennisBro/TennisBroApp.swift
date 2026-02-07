import SwiftUI
import SwiftData

@main
struct TennisBroApp: App {
    @StateObject private var multipeerService = MultipeerService()
    @StateObject private var watchConnector = WatchConnector()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(multipeerService)
                .environmentObject(watchConnector)
        }
        .modelContainer(for: [Match.self, RallySession.self, Player.self])
    }
}
