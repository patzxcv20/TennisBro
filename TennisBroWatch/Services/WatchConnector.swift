import Foundation
import WatchConnectivity
import Combine

final class WatchConnector: NSObject, ObservableObject {

    // MARK: - Published Properties

    @Published var receivedMatchState: MatchState?
    @Published var isReachable: Bool = false

    var onCommandReceived: ((String) -> Void)?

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

    /// Sends a subtract point command to the paired iPhone.
    func sendSubtractPoint(player: Int) {
        let message: [String: Any] = [
            AppConstants.WatchMessage.commandKey: AppConstants.WatchMessage.subtractPointCommand,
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

    /// Sends fitness data to the paired iPhone.
    func sendFitnessData(calories: Double, avgHeartRate: Double, maxHeartRate: Double) {
        let fitnessDict: [String: Double] = [
            "calories": calories,
            "avgHeartRate": avgHeartRate,
            "maxHeartRate": maxHeartRate
        ]
        let message: [String: Any] = [
            AppConstants.WatchMessage.fitnessDataKey: fitnessDict
        ]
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

    /// Re-check application context for any state updates received while suspended.
    /// Also re-activates the session if needed and requests fresh state from iPhone.
    func checkForMissedContext() {
        if session.activationState != .activated {
            session.activate()
        }

        let context = session.receivedApplicationContext
        if !context.isEmpty {
            processReceivedPayload(context)
        }

        // Ask iPhone to re-send the latest match state
        sendCommand(AppConstants.WatchMessage.requestStateCommand)
    }

    // MARK: - Decode Helpers

    private func decodeMatchState(from data: Any) -> MatchState? {
        guard let jsonData = data as? Data else { return nil }
        return try? JSONDecoder().decode(MatchState.self, from: jsonData)
    }

    private func processReceivedPayload(_ payload: [String: Any]) {
        if let matchData = payload[AppConstants.WatchMessage.matchStateKey] {
            if let state = decodeMatchState(from: matchData) {
                DispatchQueue.main.async {
                    self.receivedMatchState = state
                }
            }
        }

        if let command = payload[AppConstants.WatchMessage.commandKey] as? String {
            DispatchQueue.main.async {
                self.onCommandReceived?(command)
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

        // Check for any application context that arrived while we were suspended
        let context = session.receivedApplicationContext
        if !context.isEmpty {
            processReceivedPayload(context)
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
