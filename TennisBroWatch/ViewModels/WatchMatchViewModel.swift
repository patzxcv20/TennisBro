import Foundation
import Combine

@MainActor
final class WatchMatchViewModel: ObservableObject {

    @Published var matchState: MatchState?
    @Published var rallyState = RallyState()
    @Published var heartRate: Double = 0
    @Published var calories: Double = 0
    @Published var duration: String = "00:00"
    @Published var isWorkoutActive: Bool = false

    private let watchConnector: WatchConnector
    private let workoutService: WorkoutService
    private var cancellables = Set<AnyCancellable>()

    init() {
        self.watchConnector = WatchConnector()
        self.workoutService = WorkoutService()
        setupBindings()
    }

    private func setupBindings() {
        watchConnector.$receivedMatchState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self, let state else { return }
                self.matchState = state
            }
            .store(in: &cancellables)

        watchConnector.$receivedRallyState
            .receive(on: DispatchQueue.main)
            .sink { [weak self] state in
                guard let self, let state else { return }
                self.rallyState = state
            }
            .store(in: &cancellables)

        workoutService.$heartRate
            .receive(on: DispatchQueue.main)
            .assign(to: &$heartRate)

        workoutService.$activeCalories
            .receive(on: DispatchQueue.main)
            .assign(to: &$calories)

        workoutService.$elapsedTime
            .receive(on: DispatchQueue.main)
            .map { elapsed in
                let minutes = Int(elapsed) / 60
                let seconds = Int(elapsed) % 60
                return String(format: "%02d:%02d", minutes, seconds)
            }
            .assign(to: &$duration)

        workoutService.$isActive
            .receive(on: DispatchQueue.main)
            .assign(to: &$isWorkoutActive)
    }

    // MARK: - Score

    func scorePoint(for player: Int) {
        if var current = matchState {
            current = ScoreEngine.scorePoint(for: player, state: current)
            matchState = current
        }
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

    // MARK: - Rally

    func incrementRally() {
        rallyState.rallyCount += 1

        if !rallyState.isActive {
            rallyState.isActive = true
            rallyState.startTime = Date()
        }

        if rallyState.rallyCount > rallyState.bestRally {
            rallyState.bestRally = rallyState.rallyCount
        }
        rallyState.totalRallies += 1
    }

    func resetRally() {
        rallyState.rallyCount = 0
    }
}
