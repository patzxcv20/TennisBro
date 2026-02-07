import Foundation
import HealthKit

// MARK: - Workout Summary

struct WorkoutSummary: Sendable {
    let calories: Double    // kcal
    let avgHR: Double       // bpm
    let maxHR: Double       // bpm
}

// MARK: - HealthService Errors

enum HealthServiceError: Error, LocalizedError {
    case healthKitNotAvailable
    case authorizationDenied
    case noData
    case queryFailed(underlying: Error)

    var errorDescription: String? {
        switch self {
        case .healthKitNotAvailable:
            return "HealthKit is not available on this device."
        case .authorizationDenied:
            return "HealthKit authorization was denied."
        case .noData:
            return "No HealthKit data found for the specified date range."
        case .queryFailed(let underlying):
            return "HealthKit query failed: \(underlying.localizedDescription)"
        }
    }
}

// MARK: - HealthService

final class HealthService: Sendable {

    private let healthStore: HKHealthStore

    init() {
        self.healthStore = HKHealthStore()
    }

    // MARK: Authorization

    /// Requests authorization to read active energy burned and heart rate data.
    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw HealthServiceError.healthKitNotAvailable
        }

        let readTypes: Set<HKObjectType> = [
            HKQuantityType(.activeEnergyBurned),
            HKQuantityType(.heartRate),
            HKObjectType.workoutType()
        ]

        // Share types allow writing workouts if needed in the future.
        let shareTypes: Set<HKSampleType> = [
            HKObjectType.workoutType()
        ]

        try await healthStore.requestAuthorization(toShare: shareTypes, read: readTypes)
        print("[HealthService] Authorization granted.")
    }

    // MARK: Fetch Workout Data

    /// Fetches aggregated workout data for the given date range.
    ///
    /// Returns a `WorkoutSummary` containing total calories burned,
    /// average heart rate, and maximum heart rate.
    func fetchWorkoutData(
        startDate: Date,
        endDate: Date
    ) async throws -> WorkoutSummary {
        async let caloriesResult = fetchActiveCalories(startDate: startDate, endDate: endDate)
        async let heartRateResult = fetchHeartRateStatistics(startDate: startDate, endDate: endDate)

        let calories = try await caloriesResult
        let (avgHR, maxHR) = try await heartRateResult

        return WorkoutSummary(
            calories: calories,
            avgHR: avgHR,
            maxHR: maxHR
        )
    }

    // MARK: - Private Queries

    /// Fetches total active energy burned (kcal) for the given date range.
    private func fetchActiveCalories(
        startDate: Date,
        endDate: Date
    ) async throws -> Double {
        let energyType = HKQuantityType(.activeEnergyBurned)
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: energyType,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, statistics, error in
                if let error {
                    continuation.resume(throwing: HealthServiceError.queryFailed(underlying: error))
                    return
                }

                guard let sum = statistics?.sumQuantity() else {
                    continuation.resume(returning: 0.0)
                    return
                }

                let kcal = sum.doubleValue(for: .kilocalorie())
                continuation.resume(returning: kcal)
            }

            healthStore.execute(query)
        }
    }

    /// Fetches average and maximum heart rate (bpm) for the given date range.
    private func fetchHeartRateStatistics(
        startDate: Date,
        endDate: Date
    ) async throws -> (avgHR: Double, maxHR: Double) {
        let heartRateType = HKQuantityType(.heartRate)
        let predicate = HKQuery.predicateForSamples(
            withStart: startDate,
            end: endDate,
            options: .strictStartDate
        )
        let bpmUnit = HKUnit.count().unitDivided(by: .minute())

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: heartRateType,
                quantitySamplePredicate: predicate,
                options: [.discreteAverage, .discreteMax]
            ) { _, statistics, error in
                if let error {
                    continuation.resume(throwing: HealthServiceError.queryFailed(underlying: error))
                    return
                }

                let avgHR = statistics?.averageQuantity()?.doubleValue(for: bpmUnit) ?? 0.0
                let maxHR = statistics?.maximumQuantity()?.doubleValue(for: bpmUnit) ?? 0.0

                continuation.resume(returning: (avgHR: avgHR, maxHR: maxHR))
            }

            healthStore.execute(query)
        }
    }
}
