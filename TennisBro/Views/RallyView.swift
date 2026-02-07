import SwiftUI

struct RallyView: View {
    @EnvironmentObject var multipeerService: MultipeerService
    @EnvironmentObject var watchConnector: WatchConnector
    @StateObject private var viewModel = RallyViewModel()
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        VStack(spacing: 24) {
            // Timer
            Text(viewModel.rallyState.durationFormatted)
                .font(.system(size: 24, design: .monospaced))
                .foregroundStyle(.secondary)

            Spacer()

            // Rally Count
            VStack(spacing: 8) {
                Text("Rally Count")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                Text("\(viewModel.rallyState.rallyCount)")
                    .font(.system(size: 96, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                    .animation(.default, value: viewModel.rallyState.rallyCount)
            }

            // Best Rally
            HStack {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                Text("Best: \(viewModel.rallyState.bestRally)")
                    .font(.title3.bold())
            }

            // Total Rallies
            Text("Total Rallies: \(viewModel.rallyState.totalRallies)")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer()

            // Controls
            HStack(spacing: 24) {
                // Reset current rally
                Button {
                    viewModel.resetCurrentRally()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.title2)
                        .frame(width: 64, height: 64)
                        .background(.red.opacity(0.15))
                        .foregroundStyle(.red)
                        .clipShape(Circle())
                }

                // Tap to count
                Button {
                    viewModel.incrementRally()
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: "hand.tap.fill")
                            .font(.system(size: 32))
                        Text("TAP")
                            .font(.caption.bold())
                    }
                    .frame(width: 120, height: 120)
                    .background(.green.gradient)
                    .foregroundStyle(.white)
                    .clipShape(Circle())
                }

                // End rally (save best)
                Button {
                    viewModel.endRally()
                } label: {
                    Image(systemName: "checkmark")
                        .font(.title2)
                        .frame(width: 64, height: 64)
                        .background(.blue.opacity(0.15))
                        .foregroundStyle(.blue)
                        .clipShape(Circle())
                }
            }

            // Start / Stop
            Button {
                if viewModel.rallyState.isActive {
                    viewModel.stopSession()
                    saveSession()
                } else {
                    viewModel.startSession()
                }
            } label: {
                Text(viewModel.rallyState.isActive ? "Stop Session" : "Start Session")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(viewModel.rallyState.isActive ? Color.red.gradient : Color.green.gradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .navigationTitle("Knock (Rally)")
        .onAppear {
            viewModel.multipeerService = multipeerService
            viewModel.watchConnector = watchConnector
        }
    }

    private func saveSession() {
        guard let startTime = viewModel.rallyState.startTime else { return }
        let duration = Date().timeIntervalSince(startTime)
        let session = RallySession(from: viewModel.rallyState, duration: duration)
        modelContext.insert(session)
    }
}

#Preview {
    NavigationStack {
        RallyView()
            .environmentObject(MultipeerService())
            .environmentObject(WatchConnector())
    }
}
