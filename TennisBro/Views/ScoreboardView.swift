import SwiftUI

struct ScoreboardView: View {
    @EnvironmentObject var multipeerService: MultipeerService
    @EnvironmentObject var watchConnector: WatchConnector
    @StateObject private var viewModel: MatchViewModel
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var showEndConfirm = false
    @State private var subtractPlayer: Int? = nil
    @State private var waitingForFitness = false
    @State private var fitnessTimeoutTask: Task<Void, Never>?

    init(initialState: MatchState) {
        _viewModel = StateObject(wrappedValue: MatchViewModel(state: initialState))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Match info header
            HStack {
                Text(viewModel.state.matchType.rawValue)
                Spacer()
                Text(viewModel.state.matchFormat.rawValue)
                Spacer()
                Text(viewModel.elapsedDisplay)
                    .monospacedDigit()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.horizontal)
            .padding(.top, 8)

            // Sets score
            setsScoreView
                .padding(.vertical, 12)

            Divider()

            // Current game score
            currentGameView
                .padding(.vertical, 20)

            Divider()

            // Score buttons
            scoreButtons
                .padding(.vertical, 24)

            Spacer()

            // End match button
            if viewModel.state.isMatchOver {
                matchOverView
            }
        }
        .navigationTitle("Scoreboard")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("End") {
                    showEndConfirm = true
                }
                .foregroundStyle(.red)
            }
        }
        .alert("End Match?", isPresented: $showEndConfirm) {
            Button("Cancel", role: .cancel) { }
            Button("End Match", role: .destructive) {
                endMatch()
            }
        }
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
                    viewModel.subtractPoint(for: player)
                }
                subtractPlayer = nil
            }
        }
        .onAppear {
            viewModel.multipeerService = multipeerService
            viewModel.watchConnector = watchConnector
            watchConnector.onScorePointReceived = { player in
                viewModel.scorePoint(for: player)
            }
            watchConnector.onSubtractPointReceived = { player in
                viewModel.subtractPoint(for: player)
            }
            watchConnector.onFitnessDataReceived = { calories, avgHR, maxHR in
                viewModel.updateFitness(calories: calories, avgHeartRate: avgHR, maxHeartRate: maxHR)
            }
            watchConnector.onRequestStateReceived = {
                watchConnector.sendMatchState(viewModel.state)
            }
            watchConnector.onWatchBecameReachable = {
                watchConnector.sendMatchState(viewModel.state)
            }
        }
        .onDisappear {
            watchConnector.clearCallbacks()
            fitnessTimeoutTask?.cancel()
        }
        .onChange(of: multipeerService.receivedData) { _, data in
            if let data, let state = MatchState.fromData(data) {
                viewModel.previousState = viewModel.state
                viewModel.state = state
            }
        }
    }

    private var subtractAlertTitle: String {
        guard let player = subtractPlayer else { return "" }
        let name = player == 1 ? viewModel.state.player1.name : viewModel.state.player2.name
        return "Subtract point from \(name)?"
    }

    // MARK: - Sets Score

    private var setsScoreView: some View {
        VStack(spacing: 8) {
            HStack(spacing: 0) {
                // Player names column
                VStack(alignment: .leading, spacing: 4) {
                    playerNameRow(viewModel.state.player1, isServing: viewModel.state.servingPlayer == 1)
                    playerNameRow(viewModel.state.player2, isServing: viewModel.state.servingPlayer == 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Sets columns
                ForEach(0..<viewModel.state.gamesPlayer1.count, id: \.self) { setIdx in
                    VStack(spacing: 4) {
                        Text("\(viewModel.state.gamesPlayer1[setIdx])")
                            .fontWeight(setIdx == viewModel.state.currentSet ? .bold : .regular)
                        Text("\(viewModel.state.gamesPlayer2[setIdx])")
                            .fontWeight(setIdx == viewModel.state.currentSet ? .bold : .regular)
                    }
                    .frame(width: 32)
                    .font(.title3.monospacedDigit())
                }
            }
            .padding(.horizontal)
        }
    }

    private func playerNameRow(_ player: PlayerInfo, isServing: Bool) -> some View {
        HStack(spacing: 6) {
            if isServing {
                Image(systemName: "tennisball.fill")
                    .font(.caption)
                    .foregroundStyle(.yellow)
            }
            Text(player.displayName)
                .font(.headline)
                .lineLimit(1)
        }
        .frame(height: 28)
    }

    // MARK: - Current Game

    private var currentGameView: some View {
        VStack(spacing: 8) {
            if viewModel.state.isDeuce {
                Text("DEUCE")
                    .font(.title.bold())
                    .foregroundStyle(.orange)
            } else if viewModel.state.isTiebreak {
                Text("TIEBREAK")
                    .font(.caption.bold())
                    .foregroundStyle(.red)
            }

            HStack(spacing: 40) {
                VStack(spacing: 4) {
                    Text(viewModel.state.player1.name)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(viewModel.state.player1PointDisplay)
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }

                Text(":")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)

                VStack(spacing: 4) {
                    Text(viewModel.state.player2.name)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(viewModel.state.player2PointDisplay)
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
            }
        }
    }

    // MARK: - Score Buttons

    private var scoreButtons: some View {
        VStack(spacing: 12) {
            // Add point buttons
            HStack(spacing: 24) {
                Button {
                    viewModel.scorePoint(for: 1)
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 48))
                        Text(viewModel.state.player1.name)
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(.green.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .disabled(viewModel.state.isMatchOver)

                Button {
                    viewModel.scorePoint(for: 2)
                } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 48))
                        Text(viewModel.state.player2.name)
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(.blue.opacity(0.15))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .disabled(viewModel.state.isMatchOver)
            }

            // Subtract point buttons
            HStack(spacing: 24) {
                Button {
                    subtractPlayer = 1
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "minus.circle")
                            .font(.system(size: 16))
                        Text(viewModel.state.player1.name)
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(.red.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .disabled(!viewModel.canSubtract(for: 1))

                Button {
                    subtractPlayer = 2
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "minus.circle")
                            .font(.system(size: 16))
                        Text(viewModel.state.player2.name)
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(.red.opacity(0.1))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .disabled(!viewModel.canSubtract(for: 2))
            }
        }
        .padding(.horizontal)
        .foregroundStyle(.primary)
    }

    // MARK: - Match Over

    private var matchOverView: some View {
        VStack(spacing: 16) {
            let winnerName = viewModel.state.winner == 1
                ? viewModel.state.player1.displayName
                : viewModel.state.player2.displayName

            Text("\(winnerName) Wins!")
                .font(.title.bold())
                .foregroundStyle(.green)

            Text(TennisScoring.scoreSummary(for: viewModel.state))
                .font(.title3)

            Button {
                endMatch()
            } label: {
                Text("Save & Exit")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.green.gradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(.horizontal)
        }
        .padding(.bottom, 24)
    }

    private func endMatch() {
        // Tell Watch to send fitness data back before we save
        watchConnector.sendCommand(AppConstants.WatchMessage.endMatchCommand)
        multipeerService.disconnect()
        waitingForFitness = true

        // Listen for fitness data arrival
        watchConnector.onFitnessDataReceived = { calories, avgHR, maxHR in
            viewModel.updateFitness(calories: calories, avgHeartRate: avgHR, maxHeartRate: maxHR)
            guard waitingForFitness else { return }
            waitingForFitness = false
            fitnessTimeoutTask?.cancel()
            saveAndDismiss()
        }

        // Safety net: save after 5 seconds even if fitness data doesn't arrive
        fitnessTimeoutTask = Task {
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, waitingForFitness else { return }
            waitingForFitness = false
            saveAndDismiss()
        }
    }

    private func saveAndDismiss() {
        var finalState = viewModel.state
        if finalState.endTime == nil {
            finalState.endTime = Date()
        }
        let match = Match(from: finalState)
        modelContext.insert(match)
        dismiss()
    }
}
