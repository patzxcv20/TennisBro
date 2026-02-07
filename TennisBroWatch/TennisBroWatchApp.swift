import SwiftUI

@main
struct TennisBroWatchApp: App {
    @StateObject private var viewModel = WatchMatchViewModel()

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                WatchScoreView()
            }
            .environmentObject(viewModel)
        }
    }
}
