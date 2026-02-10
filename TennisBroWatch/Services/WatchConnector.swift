import Foundation
import WatchConnectivity
import Combine

final class WatchConnector: NSObject, ObservableObject {

    // MARK: - Published Properties

    @Published var receivedMatchState: MatchState?
    @Published var isReachable: Bool = false

    var onCommandReceived: ((String) -> Void)?

    // MARK: - Private Properties

    private struct PendingControlMessage {
        let payload: [String: Any]
        let updateApplicationContext: Bool
    }

    private var session: WCSession
    private var pendingControlMessages: [PendingControlMessage] = []
    private var pendingMatchState: MatchState?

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

    func sendMatchState(_ state: MatchState) {
        guard session.activationState == .activated else {
            print("[WatchConnector] Session not activated, queueing match state and re-activating...")
            pendingMatchState = state
            session.activate()
            return
        }

        guard let data = state.toData() else {
            print("[WatchConnector] Failed to encode match state")
            return
        }

        let message: [String: Any] = [
            AppConstants.WatchMessage.matchStateKey: data
        ]

        do {
            try session.updateApplicationContext(message)
        } catch {
            print("[WatchConnector] updateApplicationContext failed: \(error.localizedDescription)")
        }

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { error in
                print("[WatchConnector] sendMatchState realtime send failed: \(error.localizedDescription)")
            }
        }
    }

    func sendClearMatchState() {
        let message: [String: Any] = [
            AppConstants.WatchMessage.commandKey: AppConstants.WatchMessage.clearMatchStateCommand
        ]
        sendControlMessage(message, updateApplicationContext: true)
    }

    /// Sends an arbitrary command to the paired iPhone.
    func sendCommand(_ command: String, userInfo: [String: Any] = [:]) {
        var message: [String: Any] = [
            AppConstants.WatchMessage.commandKey: command
        ]
        for (key, value) in userInfo {
            message[key] = value
        }
        sendControlMessage(message, updateApplicationContext: false)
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
        sendControlMessage(message, updateApplicationContext: false)
    }

    func clearLocalState() {
        DispatchQueue.main.async { [weak self] in
            self?.receivedMatchState = nil
        }
    }

    // MARK: - Private Helpers

    private func sendControlMessage(
        _ message: [String: Any],
        updateApplicationContext: Bool
    ) {
        guard session.activationState == .activated else {
            print("[WatchConnector] Session not activated, queueing control message and re-activating...")
            pendingControlMessages.append(
                PendingControlMessage(
                    payload: message,
                    updateApplicationContext: updateApplicationContext
                )
            )
            session.activate()
            return
        }

        if updateApplicationContext {
            do {
                try session.updateApplicationContext(message)
            } catch {
                print("[WatchConnector] updateApplicationContext (control) failed: \(error.localizedDescription)")
            }
        }

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { [weak self] error in
                print("[WatchConnector] sendControlMessage failed: \(error.localizedDescription)")
                self?.session.transferUserInfo(message)
            }
        } else {
            session.transferUserInfo(message)
        }
    }

    /// Re-check application context for any state updates received while suspended.
    /// Also re-activates the session if needed and requests fresh state from iPhone.
    func checkForMissedContext(hasActiveMatch: Bool) {
        if session.activationState != .activated {
            session.activate()
        }

        let context = session.receivedApplicationContext
        if !context.isEmpty {
            processReceivedPayload(context)
        }

        // Only request state from iPhone if we have an active match
        if hasActiveMatch {
            sendCommand(AppConstants.WatchMessage.requestStateCommand)
        }
    }

    // MARK: - Decode Helpers

    private func decodeMatchState(from data: Any) -> MatchState? {
        guard let jsonData = data as? Data else { return nil }
        return MatchState.fromData(jsonData)
    }

    private func processReceivedPayload(_ payload: [String: Any]) {
        if let command = payload[AppConstants.WatchMessage.commandKey] as? String {
            if command == AppConstants.WatchMessage.clearMatchStateCommand {
                clearLocalState()
            }
            DispatchQueue.main.async { [weak self] in
                self?.onCommandReceived?(command)
            }
        }

        if let matchData = payload[AppConstants.WatchMessage.matchStateKey] {
            if let state = decodeMatchState(from: matchData) {
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    if !StateMergeResolver.shouldAccept(incoming: state, over: self.receivedMatchState) {
                        print("[WatchConnector] Ignoring stale state for current match")
                        return
                    }
                    self.receivedMatchState = state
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

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isReachable = session.isReachable

            if activationState == .activated, let pendingState = self.pendingMatchState {
                self.pendingMatchState = nil
                self.sendMatchState(pendingState)
            }

            if activationState == .activated && !self.pendingControlMessages.isEmpty {
                let queued = self.pendingControlMessages
                self.pendingControlMessages.removeAll()
                for item in queued {
                    self.sendControlMessage(
                        item.payload,
                        updateApplicationContext: item.updateApplicationContext
                    )
                }
            }
        }

        // Check for any application context that arrived while we were suspended
        let context = session.receivedApplicationContext
        if !context.isEmpty {
            processReceivedPayload(context)
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async { [weak self] in
            self?.isReachable = session.isReachable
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
