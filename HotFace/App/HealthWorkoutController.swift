import HealthKit
import TrainingAdapters

@MainActor
final class HealthWorkoutController: NSObject, HKWorkoutSessionDelegate, HealthWorkoutSession {
    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private let recoveryKey = "activeHealthWorkoutID"
    private weak var lifecycle: HealthWorkoutLifecycle?
    private enum Failure: Error { case unavailable }

    var active: Bool { session != nil }
    var authorized: Bool { store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized }

    func configure(_ lifecycle: HealthWorkoutLifecycle) {
        self.lifecycle = lifecycle
        let defaults = UserDefaults.standard
        let previousID = defaults.string(forKey: recoveryKey).flatMap(UUID.init(uuidString:))
        let trialKey = "healthWorkoutTrialInProgress"
        guard previousID != nil || defaults.bool(forKey: trialKey) else { return }
        lifecycle.recover(previousID) { [self] in
            defer { defaults.removeObject(forKey: trialKey) }
            guard let previous = try await store.recoverActiveWorkoutSession() else { return }
            guard previous.state == .running || previous.state == .paused else {
                discard(previous)
                return
            }
            session = previous
            previous.delegate = self
        }
    }

    func authorize() async throws -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { throw Failure.unavailable }
        let workoutType = HKObjectType.workoutType()
        if store.authorizationStatus(for: workoutType) == .notDetermined {
            try await store.requestAuthorization(toShare: [workoutType], read: [])
        }
        return authorized
    }

    func start(_ id: UUID) throws {
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        let current = try HKWorkoutSession(healthStore: store, configuration: configuration)
        session = current
        current.delegate = self
        UserDefaults.standard.set(id.uuidString, forKey: recoveryKey)
        current.startActivity(with: .now)
    }

    func end() {
        if let session { discard(session) }
        session = nil
        UserDefaults.standard.removeObject(forKey: recoveryKey)
    }

    private func discard(_ session: HKWorkoutSession) {
        // HotFace owns the training record. HealthKit provides the active workout lifetime.
        session.delegate = nil
        session.associatedWorkoutBuilder().discardWorkout()
        if session.state != .ended { session.end() }
    }

    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession, didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState, date: Date
    ) {
        Task { @MainActor in
            guard session === workoutSession else { return }
            switch toState {
            case .running: lifecycle?.didStart()
            case .ended, .stopped:
                lifecycle?.didFail()
            default: break
            }
        }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        Task { @MainActor in
            guard session === workoutSession else { return }
            lifecycle?.didFail()
        }
    }
}
