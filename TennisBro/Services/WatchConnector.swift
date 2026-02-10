import Foundation
import WatchConnectivity

final class WatchConnector: NSObject, ObservableObject {

    @Published var isWatchReachable: Bool = false
    @Published var latestMatchState: MatchState?
    @Published var lastReceivedCommand: String?
    @Published var lastReceivedPlayer: Int?

    var onScorePointReceived: ((Int) -> Void)?
    var onSubtractPointReceived: ((Int) -> Void)?
    var onFitnessDataReceived: ((Double, Double, Double) -> Void)?
    var onRequestStateReceived: (() -> Void)?
    var onWatchBecameReachable: (() -> Void)?

    private var wcSession: WCSession?
    private var pendingMatchState: MatchState?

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
                // Fall back to transferUserInfo on failure
                session.transferUserInfo(message)
            }
        } else {
            // Queue for delivery when Watch becomes reachable
            session.transferUserInfo(message)
        }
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
    }

    func sendCommand(_ command: String) {
        guard let session = wcSession else { return }

        if session.activationState != .activated {
            print("[WatchConnector] sendCommand: session not activated, re-activating...")
            session.activate()
            return
        }

        let message: [String: Any] = [
            AppConstants.WatchMessage.commandKey: command
        ]

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { error in
                print("[WatchConnector] sendCommand failed: \(error.localizedDescription)")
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
                self.latestMatchState = state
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
