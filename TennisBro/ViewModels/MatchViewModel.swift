import Foundation
import Combine

@MainActor
class MatchViewModel: ObservableObject {
    @Published var state: MatchState
    @Published var elapsedDisplay: String = "0:00"

    var multipeerService: MultipeerService?
    var watchConnector: WatchConnector?

    var previousState: MatchState?
    private var timer: Timer?

    func canSubtract(for player: Int) -> Bool {
        previousState != nil && state.lastScorer == player && !state.isMatchOver
    }

    init(state: MatchState) {
        self.state = state
        startTimer()
    }

    deinit {
        timer?.invalidate()
    }

    func scorePoint(for player: Int) {
        guard !state.isMatchOver else { return }

        previousState = state
        state = ScoreEngine.scorePoint(for: player, state: state)
        state.lastScorer = player
        state.markUpdated()
        syncState()
    }

    func subtractPoint(for player: Int) {
        guard canSubtract(for: player), let previous = previousState else { return }
        state = previous
        previousState = nil
        state.markUpdated()
        syncState()
    }

    func updateFitness(calories: Double, avgHeartRate: Double, maxHeartRate: Double) {
        state.totalCalories = calories
        state.avgHeartRate = avgHeartRate
        state.maxHeartRate = maxHeartRate
        state.markUpdated()
        syncState()
    }

    @discardableResult
    func applyIncomingState(_ incoming: MatchState) -> Bool {
        guard StateMergeResolver.shouldAccept(incoming: incoming, over: state) else {
            return false
        }
        previousState = nil
        state = incoming
        return true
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
                guard let self, !self.state.isMatchOver else { return }
                let elapsed = Date().timeIntervalSince(self.state.startTime)
                let minutes = Int(elapsed) / 60
                let seconds = Int(elapsed) % 60
                let display = String(format: "%d:%02d", minutes, seconds)
                if self.elapsedDisplay != display {
                    self.elapsedDisplay = display
                }
            }
        }
    }
}
