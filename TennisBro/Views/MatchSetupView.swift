import SwiftUI

struct MatchSetupView: View {
    @EnvironmentObject var multipeerService: MultipeerService
    @State private var matchType: MatchType = .singles
    @State private var matchFormat: MatchFormat = .bestOf3
    @State private var playerName = ""
    @State private var partnerName = ""
    @State private var showNearbyPlayers = false

    var body: some View {
        Form {
            Section("Your Info") {
                TextField("Your Name", text: $playerName)
                    .textContentType(.name)
                if matchType == .doubles {
                    TextField("Partner Name", text: $partnerName)
                        .textContentType(.name)
                }
            }

            Section("Match Type") {
                Picker("Type", selection: $matchType) {
                    ForEach(MatchType.allCases, id: \.self) { type in
                        Text(type.rawValue).tag(type)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Format") {
                Picker("Format", selection: $matchFormat) {
                    ForEach(MatchFormat.allCases, id: \.self) { format in
                        Text(format.rawValue).tag(format)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section {
                Button {
                    showNearbyPlayers = true
                } label: {
                    Label("Find Opponent", systemImage: "antenna.radiowaves.left.and.right")
                        .frame(maxWidth: .infinity)
                }
                .disabled(playerName.isEmpty)
            }
        }
        .navigationTitle("Match Setup")
        .navigationDestination(isPresented: $showNearbyPlayers) {
            NearbyPlayersView(
                matchType: matchType,
                matchFormat: matchFormat,
                playerName: playerName,
                partnerName: partnerName.isEmpty ? nil : partnerName
            )
        }
    }
}

#Preview {
    NavigationStack {
        MatchSetupView()
            .environmentObject(MultipeerService())
    }
}
