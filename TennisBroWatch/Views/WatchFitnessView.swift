import SwiftUI

struct WatchFitnessView: View {
    @EnvironmentObject var viewModel: WatchMatchViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                // Heart Rate
                VStack(spacing: 2) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.red)

                    Text("\(Int(viewModel.heartRate))")
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundColor(.red)

                    Text("BPM")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)
                }

                Divider()

                // Calories
                HStack {
                    Image(systemName: "flame.fill")
                        .foregroundColor(.orange)
                        .font(.system(size: 14))

                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(Int(viewModel.calories))")
                            .font(.system(size: 18, weight: .semibold, design: .rounded))
                        Text("Calories")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }

                    Spacer()
                }

                // Duration
                HStack {
                    Image(systemName: "clock.fill")
                        .foregroundColor(.cyan)
                        .font(.system(size: 14))

                    VStack(alignment: .leading, spacing: 1) {
                        Text(viewModel.duration)
                            .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        Text("Duration")
                            .font(.system(size: 10))
                            .foregroundColor(.secondary)
                    }

                    Spacer()
                }

                // Match fitness stats
                if let match = viewModel.matchState {
                    if let avgHR = match.avgHeartRate, avgHR > 0 {
                        Divider()
                        HStack {
                            Text("Avg HR")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("\(Int(avgHR)) BPM")
                                .font(.system(size: 12, weight: .medium))
                        }
                    }

                    if let maxHR = match.maxHeartRate, maxHR > 0 {
                        HStack {
                            Text("Max HR")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("\(Int(maxHR)) BPM")
                                .font(.system(size: 12, weight: .medium))
                        }
                    }
                }

                Divider()

                // Workout Toggle
                Button {
                    if viewModel.isWorkoutActive {
                        viewModel.stopWorkout()
                    } else {
                        viewModel.startWorkout()
                    }
                } label: {
                    HStack {
                        Image(systemName: viewModel.isWorkoutActive ? "stop.fill" : "play.fill")
                        Text(viewModel.isWorkoutActive ? "Stop Workout" : "Start Workout")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(viewModel.isWorkoutActive ? .red : .green)
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("Fitness")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        WatchFitnessView()
    }
    .environmentObject(WatchMatchViewModel())
}
