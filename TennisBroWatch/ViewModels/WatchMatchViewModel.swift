import Foundation
import Combine
import os

private let log = Logger(subsystem: "com.mac.TennisBro.watchkitapp", category: "WatchMatchVM")

@MainActor
final class WatchMatchViewModel: ObservableObject {

    @Published var matchState: MatchState?
    @Published var heartRate: Double = 0
    @Published var calories: Double = 0
    @Published var duration: String = "00:00"
    @Published var isWorkoutActive: Bool = false
    @Published var showMatchSummary: Bool = false
    @Published var showDisconnected: Bool = false
    @Published var gestureDetected: Bool = false
    @Published var isGestureActive: Bool = false
    @Published var gestureEnabled: Bool = true

    private let watchConnector: WatchConnector
    private let workoutService: WorkoutService
    let motionService: MotionService
    private var cancellables = Set<AnyCancellable>()
    private var maxHeartRate: Double = 0
    private var disconnectTask: Task<Void, Never>?
    private var previousState: MatchState?
    private var dismissedMatchId: String?
    private var pendingClear: Bool = false

    init() {
        self.watchConnector = WatchConnector()
        self.workoutService = WorkoutService()
        self.motionService = MotionService()
        setupBindings()
    }

    private func setupBindings() {
        watchConnector.onCommandReceived = { [weak self] command in
            guard let self else { return }
            if command == AppConstants.WatchMessage.endMatchCommand {
                self.sendFitnessToPhone()
                self.showMatchSummary = true
                self.stopWorkout()
            } else if command == AppConstants.WatchMessage.clearMatchStateCommand {
                self.showDisconnected = false
                if self.showMatchSummary {
                    // Don't clear yet — user is reading the summary.
                    // clearCurrentState() will run when they tap "Done".
                    self.pendingClear = true
                } else {
                    self.clearCurrentState()
                }
            }
        }

        watchConnector.$receivedMatchState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] incoming in
                guard let self else { return }
                // Ignore re-delivered state for a match already dismissed
                if let incoming, incoming.matchId == self.dismissedMatchId {
                    return
                }
                if incoming != nil {
                    self.showDisconnected = false
                }
                if incoming?.matchId != self.matchState?.matchId {
                    self.previousState = nil
                    self.showMatchSummary = false
                    self.dismissedMatchId = nil
                }
                self.matchState = incoming
                self.updateMotionMonitoring()
            }
            .store(in: &cancellables)

        watchConnector.$isReachable
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] reachable in
                guard let self else { return }
                if !reachable && self.matchState != nil && !self.showMatchSummary {
                    // Debounce: wait 5 minutes before treating as disconnected
                    self.disconnectTask = Task { [weak self] in
                        try? await Task.sleep(for: .seconds(300))
                        guard !Task.isCancelled, let self else { return }
                        self.showDisconnected = true
                        self.stopWorkout()
                        self.clearCurrentState()
                    }
                } else {
                    // Reconnected or no active match — cancel pending disconnect
                    self.disconnectTask?.cancel()
                    self.disconnectTask = nil
                }
            }
            .store(in: &cancellables)

        workoutService.$heartRate
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] hr in
                guard let self else { return }
                self.heartRate = hr
                if hr > self.maxHeartRate {
                    self.maxHeartRate = hr
                }
            }
            .store(in: &cancellables)

        workoutService.$activeCalories
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .assign(to: &$calories)

        workoutService.$elapsedTime
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .map { elapsed in
                let minutes = Int(elapsed) / 60
                let seconds = Int(elapsed) % 60
                return String(format: "%02d:%02d", minutes, seconds)
            }
            .assign(to: &$duration)

        workoutService.$isActive
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .assign(to: &$isWorkoutActive)

        motionService.$gestureDetected
            .receive(on: DispatchQueue.main)
            .assign(to: &$gestureDetected)

        motionService.$isActive
            .receive(on: DispatchQueue.main)
            .assign(to: &$isGestureActive)

        motionService.onArmPumpDetected = { [weak self] in
            guard let self else { return }
            log.notice("🎾 Arm pump detected → scoring point for P1")
            self.scorePoint(for: 1)
        }
    }

    // MARK: - Score

    func scorePoint(for player: Int) {
        guard let current = matchState, !current.isMatchOver else { return }
        previousState = current

        var updated = ScoreEngine.scorePoint(for: player, state: current)
        updated.lastScorer = player
        updated.markUpdated()
        matchState = updated
        watchConnector.sendMatchState(updated)
        updateMotionMonitoring()
    }

    // MARK: - Gesture

    func toggleGesture() {
        gestureEnabled.toggle()
        updateMotionMonitoring()
    }

    private func updateMotionMonitoring() {
        let shouldBeActive = gestureEnabled
            && matchState != nil
            && matchState?.isMatchOver != true
        if shouldBeActive && !motionService.isActive {
            motionService.start()
        } else if !shouldBeActive && motionService.isActive {
            motionService.stop()
        }
    }

    // MARK: - Workout

    func startWorkout() {
        Task {
            await workoutService.startWorkout()
        }
    }

    func stopWorkout() {
        Task {
            await workoutService.stopWorkout()
        }
    }

    /// Re-check for any match state missed while the app was suspended.
    func checkForMissedUpdates() {
        watchConnector.checkForMissedContext(hasActiveMatch: matchState != nil)
    }

    // MARK: - Subtract Point

    func sendSubtractPoint(for player: Int) {
        guard let current = matchState, !current.isMatchOver else { return }
        guard current.lastScorer == player, let previous = previousState else { return }

        var updated = previous
        updated.markUpdated()
        matchState = updated
        previousState = nil
        watchConnector.sendMatchState(updated)
    }

    // MARK: - Summary

    func dismissSummary() {
        pendingClear = false
        clearCurrentState()
    }

    func dismissDisconnected() {
        clearCurrentState()
        showDisconnected = false
    }

    // MARK: - Fitness

    func sendFitnessToPhone() {
        watchConnector.sendFitnessData(
            calories: calories,
            avgHeartRate: heartRate,
            maxHeartRate: maxHeartRate
        )
    }

    private func clearCurrentState() {
        disconnectTask?.cancel()
        disconnectTask = nil
        pendingClear = false
        dismissedMatchId = matchState?.matchId
        previousState = nil
        matchState = nil
        showMatchSummary = false
        watchConnector.clearLocalState()
        updateMotionMonitoring()
    }
}
