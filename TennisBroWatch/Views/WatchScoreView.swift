import SwiftUI

struct WatchScoreView: View {
    @EnvironmentObject var viewModel: WatchMatchViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                if let match = viewModel.matchState {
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

                    NavigationLink(destination: WatchRallyView()) {
                        Label("Rally", systemImage: "arrow.triangle.2.circlepath")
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
