import SwiftUI

struct WatchScoreView: View {
    @EnvironmentObject var viewModel: WatchMatchViewModel

    @State private var subtractPlayer: Int? = nil

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if viewModel.showMatchSummary, let match = viewModel.matchState {
                    // MARK: - Match Summary
                    matchSummaryView(match: match)

                } else if let match = viewModel.matchState {
                    // MARK: - Set Scores
                    HStack(spacing: 4) {
                        Text("")
                            .frame(width: 50, alignment: .leading)
                        ForEach(0..<match.gamesPlayer1.count, id: \.self) { setIndex in
                            Text("S\(setIndex + 1)")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(.secondary)
                                .frame(width: 24)
                        }
                        Text("Pts")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                            .frame(width: 30)
                    }

                    // MARK: - Player 1 Row
                    playerRow(
                        name: match.player1.name,
                        games: match.gamesPlayer1,
                        pointDisplay: match.player1PointDisplay,
                        isServing: match.servingPlayer == 1
                    )

                    // MARK: - Player 2 Row
                    playerRow(
                        name: match.player2.name,
                        games: match.gamesPlayer2,
                        pointDisplay: match.player2PointDisplay,
                        isServing: match.servingPlayer == 2
                    )

                    Divider()
                        .padding(.vertical, 2)

                    // MARK: - Score Buttons
                    if !match.isMatchOver {
                        HStack(spacing: 8) {
                            Button {
                                viewModel.scorePoint(for: 1)
                            } label: {
                                Text("P1 +")
                                    .font(.system(size: 14, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.blue)

                            Button {
                                viewModel.scorePoint(for: 2)
                            } label: {
                                Text("P2 +")
                                    .font(.system(size: 14, weight: .semibold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.green)
                        }

                        // Subtract buttons
                        HStack(spacing: 8) {
                            Button {
                                subtractPlayer = 1
                            } label: {
                                Text("P1 -")
                                    .font(.system(size: 11, weight: .medium))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(.red)
                            .disabled(match.lastScorer != 1)

                            Button {
                                subtractPlayer = 2
                            } label: {
                                Text("P2 -")
                                    .font(.system(size: 11, weight: .medium))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(.red)
                            .disabled(match.lastScorer != 2)
                        }

                        // Gesture indicator
                        Button {
                            viewModel.toggleGesture()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: viewModel.gestureDetected ? "hand.raised.fill"
                                      : (viewModel.gestureEnabled ? "figure.tennis" : "figure.tennis"))
                                    .font(.system(size: 11))
                                Text(viewModel.gestureDetected ? "Point!"
                                     : (viewModel.gestureEnabled ? "Pump to score" : "Gesture off"))
                                    .font(.system(size: 10, weight: .medium))
                            }
                            .foregroundColor(viewModel.gestureDetected ? .green
                                             : (viewModel.gestureEnabled ? .cyan : .gray))
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text("\(match.winner == 1 ? match.player1.name : match.player2.name) Wins!")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.yellow)
                    }

                    // MARK: - Status
                    if match.isTiebreak {
                        Text("Tiebreak")
                            .font(.system(size: 10))
                            .foregroundColor(.orange)
                    }
                    if match.isDeuce {
                        Text("Deuce")
                            .font(.system(size: 10))
                            .foregroundColor(.orange)
                    }

                    Divider()
                        .padding(.vertical, 2)

                    // MARK: - Navigation Links
                    NavigationLink(destination: WatchFitnessView()) {
                        Label("Fitness", systemImage: "heart.fill")
                            .font(.system(size: 13))
                    }

                } else {
                    // No active match
                    VStack(spacing: 12) {
                        Image(systemName: "tennisball.fill")
                            .font(.system(size: 30))
                            .foregroundColor(.green)

                        Text("No Active Match")
                            .font(.system(size: 14, weight: .medium))

                        Text("Start a match from your iPhone")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 20)
                }
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("TennisBro")
        .navigationBarTitleDisplayMode(.inline)
        .alert(
            subtractAlertTitle,
            isPresented: Binding(
                get: { subtractPlayer != nil },
                set: { if !$0 { subtractPlayer = nil } }
            )
        ) {
            Button("Cancel", role: .cancel) { subtractPlayer = nil }
            Button("Confirm", role: .destructive) {
                if let player = subtractPlayer {
                    viewModel.sendSubtractPoint(for: player)
                }
                subtractPlayer = nil
            }
        }
        .onChange(of: viewModel.matchState?.isMatchOver) { _, isOver in
            if isOver == true {
                viewModel.sendFitnessToPhone()
                viewModel.showMatchSummary = true
            }
        }
        .alert("Disconnected", isPresented: $viewModel.showDisconnected) {
            Button("OK") {
                viewModel.dismissDisconnected()
            }
        } message: {
            Text("Cannot reach iPhone for over 5 minutes. The current match state has been ended.")
        }
    }

    private var subtractAlertTitle: String {
        guard let player = subtractPlayer else { return "" }
        let name = player == 1
            ? (viewModel.matchState?.player1.name ?? "P1")
            : (viewModel.matchState?.player2.name ?? "P2")
        return "Subtract point from \(name)?"
    }

    // MARK: - Match Summary

    @ViewBuilder
    private func matchSummaryView(match: MatchState) -> some View {
        VStack(spacing: 8) {
            let winnerName = match.winner == 1 ? match.player1.name : match.player2.name
            Text("\(winnerName) Wins!")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.yellow)

            // Set scores
            let setScores = (0..<match.gamesPlayer1.count).map { i in
                "\(match.gamesPlayer1[i])-\(match.gamesPlayer2[i])"
            }.joined(separator: "  ")
            Text(setScores)
                .font(.system(size: 14, weight: .semibold, design: .monospaced))

            Divider()

            // Fitness data
            VStack(spacing: 4) {
                HStack {
                    Image(systemName: "clock")
                        .font(.system(size: 11))
                    Text(viewModel.duration)
                        .font(.system(size: 12))
                    Spacer()
                }
                HStack {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.orange)
                    Text(String(format: "%.0f cal", viewModel.calories))
                        .font(.system(size: 12))
                    Spacer()
                }
                HStack {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 11))
                        .foregroundColor(.red)
                    Text(String(format: "%.0f bpm", viewModel.heartRate))
                        .font(.system(size: 12))
                    Spacer()
                }
            }

            Button("Done") {
                viewModel.dismissSummary()
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
        }
        .padding(.top, 4)
    }

    // MARK: - Player Row

    @ViewBuilder
    private func playerRow(
        name: String,
        games: [Int],
        pointDisplay: String,
        isServing: Bool
    ) -> some View {
        HStack(spacing: 4) {
            HStack(spacing: 2) {
                if isServing {
                    Circle()
                        .fill(.yellow)
                        .frame(width: 6, height: 6)
                } else {
                    Spacer()
                        .frame(width: 6)
                }
                Text(name.prefix(4))
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
            }
            .frame(width: 50, alignment: .leading)

            ForEach(0..<games.count, id: \.self) { setIndex in
                Text("\(games[setIndex])")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .frame(width: 24)
            }

            Text(pointDisplay)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(.yellow)
                .frame(width: 30)
        }
    }
}

#Preview {
    NavigationStack {
        WatchScoreView()
    }
    .environmentObject(WatchMatchViewModel())
}
