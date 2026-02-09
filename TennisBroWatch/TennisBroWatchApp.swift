import SwiftUI

@main
struct TennisBroWatchApp: App {
    @StateObject private var viewModel = WatchMatchViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                WatchScoreView()
            }
            .environmentObject(viewModel)
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    viewModel.checkForMissedUpdates()
                }
            }
        }
    }
}
