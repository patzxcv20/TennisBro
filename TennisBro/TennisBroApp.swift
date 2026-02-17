import SwiftUI
import SwiftData

@main
struct TennisBroApp: App {
    @StateObject private var multipeerService = MultipeerService()
    @StateObject private var watchConnector = WatchConnector()
    @AppStorage("playerName") private var playerName = ""
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            if playerName.trimmingCharacters(in: .whitespaces).isEmpty {
                NameSetupView()
            } else {
                HomeView()
                    .environmentObject(multipeerService)
                    .environmentObject(watchConnector)
            }
        }
        .modelContainer(for: [Match.self, Player.self])
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                watchConnector.checkForMissedContext()
            }
        }
    }
}
