import Foundation
import CoreMotion
import WatchKit
import os

private let log = Logger(subsystem: "com.mac.TennisBro.watchkitapp", category: "MotionService")

@MainActor
final class MotionService: ObservableObject {

    @Published var isActive = false
    @Published var gestureDetected = false

    var onArmPumpDetected: (() -> Void)?

    private let motionManager = CMMotionManager()
    private let operationQueue = OperationQueue()

    // Arm pump state machine: 1.5 cycles (up → down → up)
    private enum PumpPhase {
        case idle
        case upDetected
        case downDetected
    }

    private var phase: PumpPhase = .idle
    private var lastPhaseTime: TimeInterval = 0
    private var cooldownUntil: TimeInterval = 0

    private let upThreshold: Double = 2.0
    private let downThreshold: Double = -1.5
    private let cycleTimeout: TimeInterval = 1.5
    private let cooldownDuration: TimeInterval = 3.0

    init() {
        operationQueue.maxConcurrentOperationCount = 1
        operationQueue.qualityOfService = .userInteractive
    }

    func start() {
        guard motionManager.isDeviceMotionAvailable, !isActive else { return }

        motionManager.deviceMotionUpdateInterval = 1.0 / 50.0
        motionManager.startDeviceMotionUpdates(to: operationQueue) { [weak self] motion, _ in
            guard let self, let motion else { return }
            self.processMotion(motion)
        }
        isActive = true
        log.info("Started (up: \(self.upThreshold)g, down: \(self.downThreshold)g)")
    }

    func stop() {
        motionManager.stopDeviceMotionUpdates()
        isActive = false
        phase = .idle
        log.info("Stopped")
    }

    private func processMotion(_ motion: CMDeviceMotion) {
        let now = motion.timestamp
        let g = motion.gravity
        let a = motion.userAcceleration
        let verticalAccel = a.x * g.x + a.y * g.y + a.z * g.z

        if now < cooldownUntil { return }

        // Check cycle timeout
        if phase != .idle && (now - lastPhaseTime) > cycleTimeout {
            log.debug("Timeout — reset to idle")
            phase = .idle
        }

        switch phase {
        case .idle:
            if verticalAccel > upThreshold {
                phase = .upDetected
                lastPhaseTime = now
                log.info("Phase: upDetected (accel: \(String(format: "%.2f", verticalAccel))g)")
            }
        case .upDetected:
            if verticalAccel < downThreshold {
                phase = .downDetected
                lastPhaseTime = now
                log.info("Phase: downDetected (accel: \(String(format: "%.2f", verticalAccel))g)")
            }
        case .downDetected:
            if verticalAccel > upThreshold {
                log.notice("🎾 TRIGGERED! (accel: \(String(format: "%.2f", verticalAccel))g)")
                phase = .idle
                cooldownUntil = now + cooldownDuration
                Task { @MainActor in
                    self.gestureDetected = true
                    WKInterfaceDevice.current().play(.success)
                    self.onArmPumpDetected?()
                    try? await Task.sleep(for: .seconds(0.5))
                    self.gestureDetected = false
                }
            }
        }
    }
}
