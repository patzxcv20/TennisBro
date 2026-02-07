import Foundation
import WatchConnectivity
import Combine

final class WatchConnector: NSObject, ObservableObject {

    // MARK: - Published Properties

    @Published var receivedMatchState: MatchState?
    @Published var receivedRallyState: RallyState?
    @Published var isReachable: Bool = false

    // MARK: - Private Properties

    private var session: WCSession

    // MARK: - Init

    override init() {
        self.session = WCSession.default
        super.init()

        if WCSession.isSupported() {
            session.delegate = self
            session.activate()
        }
    }

    // MARK: - Send Methods

    /// Sends a score point command to the paired iPhone.
    func sendScorePoint(player: Int) {
        let message: [String: Any] = [
            AppConstants.WatchMessage.commandKey: AppConstants.WatchMessage.scorePointCommand,
            "player": player
        ]
        sendMessage(message)
    }

    /// Sends an arbitrary command to the paired iPhone.
    func sendCommand(_ command: String, userInfo: [String: Any] = [:]) {
        var message: [String: Any] = [
            AppConstants.WatchMessage.commandKey: command
        ]
        for (key, value) in userInfo {
            message[key] = value
        }
        sendMessage(message)
    }

    // MARK: - Private Helpers

    private func sendMessage(_ message: [String: Any]) {
        guard session.activationState == .activated else {
            // Fall back to transferUserInfo if session is not active
            session.transferUserInfo(message)
            return
        }

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { error in
                print("[WatchConnector] Send message error: \(error.localizedDescription)")
                // Fall back to transferUserInfo on failure
                self.session.transferUserInfo(message)
            }
        } else {
            // Phone is not reachable; queue the message via user info transfer
            session.transferUserInfo(message)
        }
    }

    // MARK: - Decode Helpers

    private func decodeMatchState(from data: Any) -> MatchState? {
        guard let jsonData = data as? Data else { return nil }
        return try? JSONDecoder().decode(MatchState.self, from: jsonData)
    }

    private func decodeRallyState(from data: Any) -> RallyState? {
        guard let jsonData = data as? Data else { return nil }
        return try? JSONDecoder().decode(RallyState.self, from: jsonData)
    }

    private func processReceivedPayload(_ payload: [String: Any]) {
        if let matchData = payload[AppConstants.WatchMessage.matchStateKey] {
            if let state = decodeMatchState(from: matchData) {
                DispatchQueue.main.async {
                    self.receivedMatchState = state
                }
            }
        }

        if let rallyData = payload[AppConstants.WatchMessage.rallyStateKey] {
            if let state = decodeRallyState(from: rallyData) {
                DispatchQueue.main.async {
                    self.receivedRallyState = state
                }
            }
        }
    }
}

// MARK: - WCSessionDelegate

extension WatchConnector: WCSessionDelegate {

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if let error {
            print("[WatchConnector] Activation failed: \(error.localizedDescription)")
        } else {
            print("[WatchConnector] Session activated with state: \(activationState.rawValue)")
        }

        DispatchQueue.main.async {
            self.isReachable = session.isReachable
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isReachable = session.isReachable
        }
    }

    // Receive messages sent via sendMessage
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        processReceivedPayload(message)
    }

    func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        processReceivedPayload(message)
        replyHandler(["status": "received"])
    }

    // Receive data sent via transferUserInfo
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        processReceivedPayload(userInfo)
    }

    // Receive application context updates
    func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        processReceivedPayload(applicationContext)
    }
}
