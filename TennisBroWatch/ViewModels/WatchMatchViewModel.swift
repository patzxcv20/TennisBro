import Foundation
import Combine

@MainActor
final class WatchMatchViewModel: ObservableObject {

    @Published var matchState: MatchState?
    @Published var heartRate: Double = 0
    @Published var calories: Double = 0
    @Published var duration: String = "00:00"
    @Published var isWorkoutActive: Bool = false
    @Published var showMatchSummary: Bool = false
    @Published var showDisconnected: Bool = false

    private let watchConnector: WatchConnector
    private let workoutService: WorkoutService
    private var cancellables = Set<AnyCancellable>()
    private var maxHeartRate: Double = 0
    private var disconnectTask: Task<Void, Never>?

    init() {
        self.watchConnector = WatchConnector()
        self.workoutService = WorkoutService()
        setupBindings()
    }

    private func setupBindings() {
        watchConnector.onCommandReceived = { [weak self] command in
            guard let self else { return }
            if command == AppConstants.WatchMessage.endMatchCommand {
                self.sendFitnessToPhone()
                self.showMatchSummary = true
                self.stopWorkout()
            }
        }

        watchConnector.$receivedMatchState
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .assign(to: &$matchState)

        watchConnector.$isReachable
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] reachable in
                guard let self else { return }
                if !reachable && self.matchState != nil && !self.showMatchSummary {
                    // Debounce: wait 15 seconds before treating as disconnected
                    self.disconnectTask = Task { [weak self] in
                        try? await Task.sleep(for: .seconds(15))
                        guard !Task.isCancelled, let self else { return }
                        self.showDisconnected = true
                        self.stopWorkout()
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
    }

    // MARK: - Score

    func scorePoint(for player: Int) {
        guard let current = matchState, !current.isMatchOver else { return }
        // Update locally for instant UI feedback
        matchState = ScoreEngine.scorePoint(for: player, state: current)
        // Send command to iPhone (source of truth)
        watchConnector.sendScorePoint(player: player)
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
        watchConnector.sendSubtractPoint(player: player)
    }

    // MARK: - Summary

    func dismissSummary() {
        matchState = nil
        showMatchSummary = false
    }

    func dismissDisconnected() {
        matchState = nil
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
}
