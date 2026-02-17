import Foundation
import WatchConnectivity
import Combine
import os

private let log = Logger(subsystem: "com.mac.TennisBro.watchkitapp", category: "WatchConnector")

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
            log.warning("Session not activated, queueing match state and re-activating")
            pendingMatchState = state
            session.activate()
            return
        }

        guard let data = state.toData() else {
            log.error("Failed to encode match state")
            return
        }

        let message: [String: Any] = [
            AppConstants.WatchMessage.matchStateKey: data
        ]

        let score = "\(state.player1PointDisplay)-\(state.player2PointDisplay)"
        let games = state.gamesPlayer1.indices.map { "\(state.gamesPlayer1[$0])-\(state.gamesPlayer2[$0])" }.joined(separator: " ")
        log.info("📤 Sending state to iOS: \(games) (\(score)) v\(state.stateVersion) reachable=\(self.session.isReachable)")

        do {
            try session.updateApplicationContext(message)
        } catch {
            log.error("applicationContext FAILED: \(error.localizedDescription)")
        }

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { error in
                log.error("sendMessage FAILED: \(error.localizedDescription)")
            }
        }
    }

    func sendClearMatchState() {
        log.info("📤 Sending clearMatchState to iOS")
        let message: [String: Any] = [
            AppConstants.WatchMessage.commandKey: AppConstants.WatchMessage.clearMatchStateCommand
        ]
        sendControlMessage(message, updateApplicationContext: true)
    }

    /// Sends an arbitrary command to the paired iPhone.
    func sendCommand(_ command: String, userInfo: [String: Any] = [:]) {
        log.info("📤 Sending command to iOS: \(command)")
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
        log.info("📤 Sending fitness to iOS: \(Int(calories))cal, avgHR=\(Int(avgHeartRate)), maxHR=\(Int(maxHeartRate))")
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
        log.info("Clearing local match state")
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
            log.warning("sendControlMessage: session not activated, queueing and re-activating")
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
                log.error("updateApplicationContext (control) FAILED: \(error.localizedDescription)")
            }
        }

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { [weak self] error in
                log.error("sendControlMessage FAILED: \(error.localizedDescription)")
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
            log.info("Checking missed context (hasActiveMatch=\(hasActiveMatch))")
            processReceivedPayload(context, via: "missedContext")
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

    private func processReceivedPayload(_ payload: [String: Any], via channel: String) {
        if let command = payload[AppConstants.WatchMessage.commandKey] as? String {
            log.info("📥 Received command from iOS: \(command) via \(channel)")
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
                    let accepted = StateMergeResolver.shouldAccept(incoming: state, over: self.receivedMatchState)
                    let score = "\(state.player1PointDisplay)-\(state.player2PointDisplay)"
                    let games = state.gamesPlayer1.indices.map { "\(state.gamesPlayer1[$0])-\(state.gamesPlayer2[$0])" }.joined(separator: " ")
                    let status = state.isMatchOver ? "MATCH OVER" : "in progress"
                    log.info("📥 Received state from iOS: \(games) (\(score)) [\(status)] v\(state.stateVersion) via \(channel) accepted=\(accepted)")
                    if !accepted {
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
            log.error("Activation failed: \(error.localizedDescription)")
        } else {
            log.info("Session activated (state: \(activationState.rawValue))")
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
            processReceivedPayload(context, via: "activationContext")
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        log.info("Reachability changed: \(session.isReachable)")
        DispatchQueue.main.async { [weak self] in
            self?.isReachable = session.isReachable
        }
    }

    // Receive messages sent via sendMessage
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        processReceivedPayload(message, via: "sendMessage")
    }

    func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        processReceivedPayload(message, via: "sendMessage")
        replyHandler(["status": "received"])
    }

    // Receive data sent via transferUserInfo
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        processReceivedPayload(userInfo, via: "transferUserInfo")
    }

    // Receive application context updates
    func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        processReceivedPayload(applicationContext, via: "applicationContext")
    }
}
