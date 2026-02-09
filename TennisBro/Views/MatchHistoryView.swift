import SwiftUI
import SwiftData

struct MatchHistoryView: View {
    @Query(sort: \Match.startTime, order: .reverse) private var matches: [Match]
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        List {
            if matches.isEmpty {
                ContentUnavailableView(
                    "No Matches Yet",
                    systemImage: "sportscourt",
                    description: Text("Your match history will appear here.")
                )
            } else {
                ForEach(matches, id: \.matchId) { match in
                    NavigationLink {
                        MatchDetailView(match: match)
                    } label: {
                        matchRow(match)
                    }
                }
                .onDelete(perform: deleteMatches)
            }
        }
        .navigationTitle("Match History")
        .toolbar {
            if !matches.isEmpty {
                EditButton()
            }
        }
    }

    private func matchRow(_ match: Match) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(match.player1Display)
                    .font(.headline)
                    .foregroundStyle(match.winner == 1 ? .green : .primary)
                Text("vs")
                    .foregroundStyle(.secondary)
                Text(match.player2Display)
                    .font(.headline)
                    .foregroundStyle(match.winner == 2 ? .green : .primary)
            }

            HStack {
                // Set scores
                let g1 = match.gamesPlayer1
                let g2 = match.gamesPlayer2
                ForEach(0..<g1.count, id: \.self) { i in
                    Text("\(g1[i])-\(g2[i])")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(match.startTime, style: .date)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Label(match.matchType, systemImage: match.matchType == "Singles" ? "person.fill" : "person.2.fill")
                Label(match.durationFormatted, systemImage: "clock")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func deleteMatches(at offsets: IndexSet) {
        for index in offsets {
            modelContext.delete(matches[index])
        }
    }
}
