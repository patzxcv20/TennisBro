import Foundation
import MultipeerConnectivity

@MainActor
class NearbyViewModel: ObservableObject {
    @Published var isSearching = false
    @Published var selectedPeer: MCPeerID?

    var multipeerService: MultipeerService?

    func startSearching() {
        multipeerService?.startAdvertising()
        multipeerService?.startBrowsing()
        isSearching = true
    }

    func stopSearching() {
        multipeerService?.stopAdvertising()
        multipeerService?.stopBrowsing()
        isSearching = false
    }

    func selectPeer(_ peer: MCPeerID) {
        selectedPeer = peer
        multipeerService?.invitePeer(peer)
    }
}
