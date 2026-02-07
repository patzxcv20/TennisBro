import Foundation
import WatchConnectivity

final class WatchConnector: NSObject, ObservableObject {

    @Published var isWatchReachable: Bool = false
    @Published var latestMatchState: MatchState?
    @Published var lastReceivedCommand: String?
    @Published var lastReceivedPlayer: Int?

    var onScorePointReceived: ((Int) -> Void)?

    private var wcSession: WCSession?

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
        guard let session = wcSession, session.activationState == .activated else { return }
        guard let data = state.toData() else { return }

        let context: [String: Any] = [
            AppConstants.WatchMessage.matchStateKey: data
        ]

        do {
            try session.updateApplicationContext(context)
        } catch {
            print("[WatchConnector] Failed to send match state: \(error.localizedDescription)")
        }
    }

    func sendRallyState(_ state: RallyState) {
        guard let session = wcSession, session.activationState == .activated else { return }
        guard let data = state.toData() else { return }

        let message: [String: Any] = [
            AppConstants.WatchMessage.rallyStateKey: data
        ]

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { error in
                print("[WatchConnector] Rally send error: \(error.localizedDescription)")
            }
        } else {
            session.transferUserInfo(message)
        }
    }

    func sendCommand(_ command: String) {
        guard let session = wcSession, session.activationState == .activated else { return }

        let message: [String: Any] = [
            AppConstants.WatchMessage.commandKey: command
        ]

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil, errorHandler: nil)
        } else {
            session.transferUserInfo(message)
        }
    }
}

// MARK: - WCSessionDelegate

extension WatchConnector: WCSessionDelegate {

    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?) {
        DispatchQueue.main.async { [weak self] in
            self?.isWatchReachable = session.isReachable
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async { [weak self] in
            self?.isWatchReachable = session.isReachable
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

            // Handle score point command from watch
            if let command = dict[AppConstants.WatchMessage.commandKey] as? String {
                self.lastReceivedCommand = command
                if command == AppConstants.WatchMessage.scorePointCommand,
                   let player = dict["player"] as? Int {
                    self.lastReceivedPlayer = player
                    self.onScorePointReceived?(player)
                }
            }

            // Handle match state from watch
            if let data = dict[AppConstants.WatchMessage.matchStateKey] as? Data,
               let state = MatchState.fromData(data) {
                self.latestMatchState = state
            }
        }
    }
}
