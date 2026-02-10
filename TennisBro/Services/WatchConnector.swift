import Foundation
import WatchConnectivity

final class WatchConnector: NSObject, ObservableObject {

    private struct PendingControlMessage {
        let payload: [String: Any]
        let updateApplicationContext: Bool
    }

    @Published var isWatchReachable: Bool = false
    @Published var latestMatchState: MatchState?
    @Published var lastReceivedCommand: String?
    @Published var lastReceivedPlayer: Int?

    var onScorePointReceived: ((Int) -> Void)?
    var onSubtractPointReceived: ((Int) -> Void)?
    var onFitnessDataReceived: ((Double, Double, Double) -> Void)?
    var onRequestStateReceived: (() -> Void)?
    var onWatchBecameReachable: (() -> Void)?
    var onMatchStateReceived: ((MatchState) -> Void)?
    var onClearMatchStateReceived: (() -> Void)?

    private var wcSession: WCSession?
    private var pendingMatchState: MatchState?
    private var pendingControlMessages: [PendingControlMessage] = []

    override init() {
        super.init()

        guard WCSession.isSupported() else { return }

        let session = WCSession.default
        session.delegate = self
        session.activate()
        wcSession = session
    }

    // MARK: - Send to Watch

    func sendMatchState(_ state: MatchState) {
        guard let session = wcSession else {
            print("[WatchConnector] No WCSession — WatchConnectivity not supported on this device")
            return
        }
        if session.activationState != .activated {
            print("[WatchConnector] Session not activated (state: \(session.activationState.rawValue)), queuing and re-activating...")
            pendingMatchState = state
            session.activate()
            return
        }
        guard session.isPaired else {
            print("[WatchConnector] No Apple Watch paired")
            return
        }
        guard session.isWatchAppInstalled else {
            print("[WatchConnector] Watch app not installed")
            return
        }
        guard let data = state.toData() else {
            print("[WatchConnector] Failed to encode match state")
            return
        }

        let message: [String: Any] = [
            AppConstants.WatchMessage.matchStateKey: data
        ]

        // Always update application context so Watch gets latest state on wake
        do {
            try session.updateApplicationContext(message)
        } catch {
            print("[WatchConnector] updateApplicationContext failed: \(error.localizedDescription)")
        }

        if session.isReachable {
            // Real-time delivery when Watch is reachable
            session.sendMessage(message, replyHandler: nil) { error in
                print("[WatchConnector] sendMessage failed: \(error.localizedDescription)")
            }
        }
    }

    func sendClearMatchState() {
        let message: [String: Any] = [
            AppConstants.WatchMessage.commandKey: AppConstants.WatchMessage.clearMatchStateCommand
        ]
        sendControlMessage(message, updateApplicationContext: true)
    }

    /// Re-activate session if needed (e.g., after long idle/suspend).
    func ensureActivated() {
        guard let session = wcSession else { return }
        if session.activationState != .activated {
            session.activate()
        }
    }

    /// Clears all callback closures to prevent retain cycles when the scoreboard is dismissed.
    func clearCallbacks() {
        onScorePointReceived = nil
        onSubtractPointReceived = nil
        onFitnessDataReceived = nil
        onRequestStateReceived = nil
        onWatchBecameReachable = nil
        onMatchStateReceived = nil
        onClearMatchStateReceived = nil
    }

    func sendCommand(_ command: String) {
        let message: [String: Any] = [
            AppConstants.WatchMessage.commandKey: command
        ]
        sendControlMessage(message, updateApplicationContext: false)
    }

    private func sendControlMessage(
        _ message: [String: Any],
        updateApplicationContext: Bool
    ) {
        guard let session = wcSession else { return }

        if session.activationState != .activated {
            print("[WatchConnector] sendControlMessage: session not activated, queueing and re-activating...")
            pendingControlMessages.append(
                PendingControlMessage(
                    payload: message,
                    updateApplicationContext: updateApplicationContext
                )
            )
            session.activate()
            return
        }

        guard session.isPaired else {
            print("[WatchConnector] sendControlMessage: no Apple Watch paired")
            return
        }
        guard session.isWatchAppInstalled else {
            print("[WatchConnector] sendControlMessage: watch app not installed")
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
            session.sendMessage(message, replyHandler: nil) { error in
                print("[WatchConnector] sendControlMessage failed: \(error.localizedDescription)")
                session.transferUserInfo(message)
            }
        } else {
            session.transferUserInfo(message)
        }
    }
}

// MARK: - WCSessionDelegate

extension WatchConnector: WCSessionDelegate {

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.isWatchReachable = session.isReachable

            if activationState == .activated, let pending = self.pendingMatchState {
                self.pendingMatchState = nil
                self.sendMatchState(pending)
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
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let wasReachable = self.isWatchReachable
            self.isWatchReachable = reachable
            if !wasReachable && reachable {
                self.onWatchBecameReachable?()
            }
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handleReceived(message)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        handleReceived(message)
        replyHandler(["status": "ok"])
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        handleReceived(userInfo)
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handleReceived(applicationContext)
    }

    private func handleReceived(_ dict: [String: Any]) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            // Handle commands from watch
            if let command = dict[AppConstants.WatchMessage.commandKey] as? String {
                self.lastReceivedCommand = command
                if command == AppConstants.WatchMessage.requestStateCommand {
                    self.onRequestStateReceived?()
                } else if command == AppConstants.WatchMessage.clearMatchStateCommand {
                    self.latestMatchState = nil
                    self.onClearMatchStateReceived?()
                } else if command == AppConstants.WatchMessage.scorePointCommand,
                   let player = dict["player"] as? Int {
                    self.lastReceivedPlayer = player
                    self.onScorePointReceived?(player)
                } else if command == AppConstants.WatchMessage.subtractPointCommand,
                          let player = dict["player"] as? Int {
                    self.onSubtractPointReceived?(player)
                }
            }

            // Handle match state from watch
            if let data = dict[AppConstants.WatchMessage.matchStateKey] as? Data,
               let state = MatchState.fromData(data) {
                if StateMergeResolver.shouldAccept(incoming: state, over: self.latestMatchState) {
                    self.latestMatchState = state
                    self.onMatchStateReceived?(state)
                }
            }

            // Handle fitness data from watch
            if let fitnessDict = dict[AppConstants.WatchMessage.fitnessDataKey] as? [String: Double] {
                let calories = fitnessDict["calories"] ?? 0
                let avgHR = fitnessDict["avgHeartRate"] ?? 0
                let maxHR = fitnessDict["maxHeartRate"] ?? 0
                self.onFitnessDataReceived?(calories, avgHR, maxHR)
            }
        }
    }
}
