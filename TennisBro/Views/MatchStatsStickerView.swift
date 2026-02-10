import SwiftUI

struct MatchStatsStickerView: View {
    let match: Match

    var body: some View {
        VStack(spacing: 12) {
            // Branding
            HStack(spacing: 6) {
                Text("\u{1F3BE}")
                    .font(.title3)
                Text("TennisBro")
                    .font(.headline.bold())
                    .foregroundStyle(.white)
            }

            // Winner
            HStack(spacing: 6) {
                Text("\u{1F3C6}")
                    .font(.title3)
                Text("\(winnerName) Wins!")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
            }

            // Set scores
            Text(setScoresText)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(.white)

            // Match info row
            HStack(spacing: 16) {
                Label(match.durationFormatted, systemImage: "clock.fill")
                Text(match.matchType)
            }
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.8))

            // Fitness row (if available)
            if match.totalCalories != nil || match.avgHeartRate != nil {
                HStack(spacing: 16) {
                    if let cal = match.totalCalories {
                        Label("\(Int(cal)) cal", systemImage: "flame.fill")
                            .foregroundStyle(.orange)
                    }
                    if let hr = match.avgHeartRate {
                        Label("\(Int(hr)) bpm", systemImage: "heart.fill")
                            .foregroundStyle(.red)
                    }
                }
                .font(.subheadline)
            }
        }
        .padding(20)
        .frame(width: 300)
        .background(Color.black.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var winnerName: String {
        match.winner == 1 ? match.player1Display : match.player2Display
    }

    private var setScoresText: String {
        let g1 = match.gamesPlayer1
        let g2 = match.gamesPlayer2
        return (0..<g1.count).map { "\(g1[$0])-\(g2[$0])" }.joined(separator: "  ")
    }
}
