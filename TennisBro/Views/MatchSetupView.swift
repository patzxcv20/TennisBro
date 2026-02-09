import SwiftUI

struct MatchSetupView: View {
    @EnvironmentObject var multipeerService: MultipeerService
    @AppStorage("playerName") private var playerName = ""
    @State private var matchType: MatchType = .singles
    @State private var matchFormat: MatchFormat = .singleSet
    @State private var partnerName = ""
    @State private var showNearbyPlayers = false
    @State private var opponentName = ""
    @State private var showSoloConfirm = false
    @State private var navigateToSoloMatch = false

    var body: some View {
        Form {
            if matchType == .doubles {
                Section("Partner") {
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
                    showSoloConfirm = true
                } label: {
                    Label("Solo Match", systemImage: "person.fill")
                        .frame(maxWidth: .infinity)
                }

                Button {
                    showNearbyPlayers = true
                } label: {
                    Label("Find Opponent", systemImage: "antenna.radiowaves.left.and.right")
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationTitle("Match Setup")
        .alert("Solo Match", isPresented: $showSoloConfirm) {
            TextField("Opponent Name", text: $opponentName)
            Button("Start") {
                if !opponentName.trimmingCharacters(in: .whitespaces).isEmpty {
                    navigateToSoloMatch = true
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Enter your opponent's name")
        }
        .navigationDestination(isPresented: $navigateToSoloMatch) {
            MatchConfirmView(
                matchType: matchType,
                matchFormat: matchFormat,
                playerName: playerName,
                partnerName: partnerName.isEmpty ? nil : partnerName,
                opponentName: opponentName.trimmingCharacters(in: .whitespaces)
            )
        }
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
