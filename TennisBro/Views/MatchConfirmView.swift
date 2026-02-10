import SwiftUI

struct MatchConfirmView: View {
    @EnvironmentObject var multipeerService: MultipeerService
    @EnvironmentObject var watchConnector: WatchConnector

    let matchType: MatchType
    let matchFormat: MatchFormat
    let playerName: String
    let partnerName: String?
    let opponentName: String

    @State private var servingFirst = 1
    @State private var showScoreboard = false
    @State private var matchState: MatchState?

    var body: some View {
        VStack(spacing: 24) {
            Text("Match Confirmation")
                .font(.title2.bold())

            // Players
            VStack(spacing: 16) {
                playerCard(
                    title: "Player 1",
                    name: playerName,
                    partner: partnerName,
                    isServing: servingFirst == 1
                )

                Text("VS")
                    .font(.title3.bold())
                    .foregroundStyle(.secondary)

                playerCard(
                    title: "Player 2",
                    name: opponentName,
                    partner: nil,
                    isServing: servingFirst == 2
                )
            }
            .padding()

            // Match Info
            VStack(spacing: 8) {
                Label(matchType.rawValue, systemImage: matchType == .singles ? "person.fill" : "person.2.fill")
                Label(matchFormat.rawValue, systemImage: "trophy.fill")
            }
            .font(.headline)
            .foregroundStyle(.secondary)

            // Serve selection
            VStack(spacing: 8) {
                Text("Who serves first?")
                    .font(.headline)
                Picker("Server", selection: $servingFirst) {
                    Text(playerName).tag(1)
                    Text(opponentName).tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
            }

            Spacer()

            Button {
                startMatch()
            } label: {
                Text("Start Match")
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(.green.gradient)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .navigationBarBackButtonHidden(showScoreboard)
        .fullScreenCover(isPresented: $showScoreboard) {
            if let state = matchState {
                NavigationStack {
                    ScoreboardView(initialState: state)
                        .environmentObject(multipeerService)
                        .environmentObject(watchConnector)
                }
            }
        }
    }

    private func playerCard(title: String, name: String, partner: String?, isServing: Bool) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(name)
                    .font(.title3.bold())
                if let partner {
                    Text("& \(partner)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if isServing {
                Image(systemName: "tennisball.fill")
                    .foregroundStyle(.yellow)
                    .font(.title2)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func startMatch() {
        let player1 = PlayerInfo(name: playerName, partnerName: partnerName)
        let player2 = PlayerInfo(name: opponentName)

        matchState = TennisScoring.newMatch(
            type: matchType,
            format: matchFormat,
            player1: player1,
            player2: player2,
            servingFirst: servingFirst
        )

        matchState?.markUpdated()

        // Send to opponent
        if let data = matchState?.toData() {
            multipeerService.send(data: data)
        }

        // Send to watch
        if let state = matchState {
            watchConnector.sendMatchState(state)
        }

        showScoreboard = true
    }
}
