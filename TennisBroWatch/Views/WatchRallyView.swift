import SwiftUI

struct WatchRallyView: View {
    @EnvironmentObject var viewModel: WatchMatchViewModel

    var body: some View {
        VStack(spacing: 8) {
            // MARK: - Rally Count Display
            Text("Rally")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.secondary)

            Text("\(viewModel.rallyState.rallyCount)")
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .foregroundColor(.green)
                .contentTransition(.numericText())
                .animation(.snappy, value: viewModel.rallyState.rallyCount)

            // MARK: - Best Rally
            HStack(spacing: 4) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.yellow)
                Text("Best: \(viewModel.rallyState.bestRally)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }

            // MARK: - Total Rallies
            Text("Total: \(viewModel.rallyState.totalRallies)")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            if !viewModel.rallyState.durationFormatted.isEmpty {
                Text(viewModel.rallyState.durationFormatted)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
            }

            Spacer()

            // MARK: - Tap to Increment
            Button {
                viewModel.incrementRally()
            } label: {
                Text("Tap to Count")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)

            // MARK: - Long Press to Reset
            Button(role: .destructive) {
                viewModel.resetRally()
            } label: {
                Text("Reset")
                    .font(.system(size: 12, weight: .medium))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .padding(.horizontal, 4)
        .navigationTitle("Rally")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        WatchRallyView()
    }
    .environmentObject(WatchMatchViewModel())
}
