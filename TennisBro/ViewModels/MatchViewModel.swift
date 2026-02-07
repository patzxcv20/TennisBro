import Foundation
import Combine

@MainActor
class MatchViewModel: ObservableObject {
    @Published var state: MatchState

    var multipeerService: MultipeerService?
    var watchConnector: WatchConnector?

    private var timer: Timer?

    init(state: MatchState) {
        self.state = state
        startTimer()
    }

    deinit {
        timer?.invalidate()
    }

    func scorePoint(for player: Int) {
        guard !state.isMatchOver else { return }

        state = ScoreEngine.scorePoint(for: player, state: state)
        syncState()
    }

    private func syncState() {
        // Send to opponent via Multipeer
        if let data = state.toData() {
            multipeerService?.send(data: data)
        }

        // Send to watch
        watchConnector?.sendMatchState(state)
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.objectWillChange.send()
            }
        }
    }
}
