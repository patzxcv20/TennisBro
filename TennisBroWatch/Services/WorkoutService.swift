import Foundation
import HealthKit
import Combine

@MainActor
final class WorkoutService: NSObject, ObservableObject {

    // MARK: - Published Properties

    @Published var heartRate: Double = 0
    @Published var activeCalories: Double = 0
    @Published var elapsedTime: TimeInterval = 0
    @Published var isActive: Bool = false

    // MARK: - Private Properties

    private let healthStore = HKHealthStore()
    private var workoutSession: HKWorkoutSession?
    private var workoutBuilder: HKLiveWorkoutBuilder?
    private var elapsedTimer: Timer?

    // MARK: - Authorization

    private func requestAuthorization() async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else {
            print("[WorkoutService] HealthKit is not available on this device.")
            return false
        }

        let typesToShare: Set<HKSampleType> = [
            HKObjectType.workoutType()
        ]

        let typesToRead: Set<HKObjectType> = [
            HKObjectType.quantityType(forIdentifier: .heartRate)!,
            HKObjectType.quantityType(forIdentifier: .activeEnergyBurned)!,
            HKObjectType.workoutType()
        ]

        do {
            try await healthStore.requestAuthorization(toShare: typesToShare, read: typesToRead)
            return true
        } catch {
            print("[WorkoutService] Authorization failed: \(error.localizedDescription)")
            return false
        }
    }

    // MARK: - Start Workout

    func startWorkout() async {
        guard !isActive else { return }

        let authorized = await requestAuthorization()
        guard authorized else { return }

        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .tennis
        configuration.locationType = .outdoor

        do {
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
            let builder = session.associatedWorkoutBuilder()

            builder.dataSource = HKLiveWorkoutDataSource(
                healthStore: healthStore,
                workoutConfiguration: configuration
            )

            session.delegate = self
            builder.delegate = self

            self.workoutSession = session
            self.workoutBuilder = builder

            session.startActivity(with: Date())

            try await builder.beginCollection(at: Date())

            isActive = true
            startElapsedTimer()

            print("[WorkoutService] Workout started.")
        } catch {
            print("[WorkoutService] Failed to start workout: \(error.localizedDescription)")
        }
    }

    // MARK: - Stop Workout

    func stopWorkout() async {
        guard isActive, let session = workoutSession, let builder = workoutBuilder else { return }

        session.end()

        do {
            try await builder.endCollection(at: Date())
            try await builder.finishWorkout()
            print("[WorkoutService] Workout finished and saved.")
        } catch {
            print("[WorkoutService] Failed to end workout: \(error.localizedDescription)")
        }

        isActive = false
        stopElapsedTimer()

        workoutSession = nil
        workoutBuilder = nil
    }

    // MARK: - Elapsed Timer

    private func startElapsedTimer() {
        let startDate = Date()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.elapsedTime = Date().timeIntervalSince(startDate)
            }
        }
    }

    private func stopElapsedTimer() {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
    }

    // MARK: - Process Statistics

    private func updateStatistics(_ statistics: HKStatistics) {
        Task { @MainActor in
            switch statistics.quantityType {
            case HKQuantityType.quantityType(forIdentifier: .heartRate):
                if let value = statistics.mostRecentQuantity() {
                    let bpm = value.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
                    self.heartRate = bpm
                }

            case HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned):
                if let value = statistics.sumQuantity() {
                    let kcal = value.doubleValue(for: .kilocalorie())
                    self.activeCalories = kcal
                }

            default:
                break
            }
        }
    }
}

// MARK: - HKWorkoutSessionDelegate

extension WorkoutService: HKWorkoutSessionDelegate {

    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
        Task { @MainActor in
            switch toState {
            case .running:
                isActive = true
            case .ended, .stopped:
                isActive = false
            default:
                break
            }
        }
    }

    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didFailWithError error: Error
    ) {
        print("[WorkoutService] Session failed: \(error.localizedDescription)")
        Task { @MainActor in
            isActive = false
        }
    }
}

// MARK: - HKLiveWorkoutBuilderDelegate

extension WorkoutService: HKLiveWorkoutBuilderDelegate {

    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {
        // Handle workout events if needed
    }

    nonisolated func workoutBuilder(
        _ workoutBuilder: HKLiveWorkoutBuilder,
        didCollectDataOf collectedTypes: Set<HKSampleType>
    ) {
        for type in collectedTypes {
            guard let quantityType = type as? HKQuantityType else { continue }

            if let statistics = workoutBuilder.statistics(for: quantityType) {
                Task { @MainActor in
                    self.updateStatistics(statistics)
                }
            }
        }
    }
}
