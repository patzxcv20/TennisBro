import Foundation
import Combine

@MainActor
class RallyViewModel: ObservableObject {
    @Published var rallyState = RallyState()

    var multipeerService: MultipeerService?
    var watchConnector: WatchConnector?

    private var timer: Timer?

    func startSession() {
        rallyState.isActive = true
        rallyState.startTime = Date()
        rallyState.rallyCount = 0
        rallyState.bestRally = 0
        rallyState.totalRallies = 0
        startTimer()
        syncState()
    }

    func stopSession() {
        rallyState.isActive = false
        timer?.invalidate()
        timer = nil
        syncState()
    }

    func incrementRally() {
        guard rallyState.isActive else { return }
        rallyState.rallyCount += 1
        syncState()
    }

    func resetCurrentRally() {
        guard rallyState.isActive else { return }
        endRally()
        rallyState.rallyCount = 0
        syncState()
    }

    func endRally() {
        guard rallyState.isActive else { return }
        if rallyState.rallyCount > rallyState.bestRally {
            rallyState.bestRally = rallyState.rallyCount
        }
        rallyState.totalRallies += 1
        rallyState.rallyCount = 0
        syncState()
    }

    private func syncState() {
        if let data = rallyState.toData() {
            multipeerService?.send(data: data)
        }
        watchConnector?.sendRallyState(rallyState)
    }

    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.objectWillChange.send()
            }
        }
    }
}
