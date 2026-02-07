import SwiftUI
import MultipeerConnectivity

struct NearbyPlayersView: View {
    @EnvironmentObject var multipeerService: MultipeerService
    let matchType: MatchType
    let matchFormat: MatchFormat
    let playerName: String
    let partnerName: String?

    @State private var showMatchConfirm = false
    @State private var opponentName = ""

    var body: some View {
        List {
            Section {
                if multipeerService.discoveredPeers.isEmpty {
                    HStack {
                        ProgressView()
                            .padding(.trailing, 8)
                        Text("Searching for nearby players...")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                } else {
                    ForEach(multipeerService.discoveredPeers, id: \.self) { peer in
                        Button {
                            multipeerService.invitePeer(peer)
                            opponentName = peer.displayName
                        } label: {
                            HStack {
                                Image(systemName: "person.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(.green)
                                Text(peer.displayName)
                                    .font(.headline)
                                Spacer()
                                Image(systemName: "plus.circle.fill")
                                    .foregroundStyle(.blue)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            } header: {
                Text("Nearby Players")
            } footer: {
                Text("Make sure both players have TennisBro open and are searching.")
            }

            if multipeerService.isConnected {
                Section("Connected") {
                    ForEach(multipeerService.connectedPeers, id: \.self) { peer in
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text(peer.displayName)
                                .font(.headline)
                        }
                    }

                    Button {
                        showMatchConfirm = true
                    } label: {
                        Text("Start Match")
                            .frame(maxWidth: .infinity)
                            .bold()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                }
            }
        }
        .navigationTitle("Find Opponent")
        .onAppear {
            multipeerService.startAdvertising()
            multipeerService.startBrowsing()
        }
        .onDisappear {
            if !showMatchConfirm {
                multipeerService.stopAdvertising()
                multipeerService.stopBrowsing()
            }
        }
        .navigationDestination(isPresented: $showMatchConfirm) {
            MatchConfirmView(
                matchType: matchType,
                matchFormat: matchFormat,
                playerName: playerName,
                partnerName: partnerName,
                opponentName: opponentName
            )
        }
    }
}
