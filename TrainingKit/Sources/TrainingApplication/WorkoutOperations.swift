import Foundation
import TrainingDomain

public struct WorkoutOperations {
    private let clock: any WorkoutClock
    private let open: () throws -> any OpenWorkoutReading & SessionCommandApplying
    public let load: OpenWorkoutQuery

    public init(clock: any WorkoutClock, open: @escaping () throws -> any OpenWorkoutReading & SessionCommandApplying) {
        self.clock = clock
        self.open = open
        load = OpenWorkoutQuery(clock: clock, openReader: { try open() })
    }

    public func start(
        sessionID: UUID, routineID: UUID, gymID: UUID, dayID: UUID, cycleID: UUID?
    ) throws -> SessionCommandResult {
        try apply(
            .init(
                sessionID: sessionID,
                action: .start(
                    routineID: routineID, gymID: gymID, dayID: dayID, cycleID: cycleID)))
    }

    /// Retry with the original command. Only a new commit may trigger a success effect.
    @discardableResult
    public func apply(_ command: SessionCommand, onCommit: () -> Void = {}) throws -> SessionCommandResult {
        let result = try open().apply(command, clock: clock)
        if result == .applied { onCommit() }
        return result
    }

    /// Refresh even a rejected control so the next tap targets the committed revision.
    @MainActor
    public func performControl(
        sessionID: UUID, exerciseID: UUID, number: Int, revision: Int?, action: WorkoutAction,
        refresh: () async -> Void, wait: (TimeInterval) async -> Void
    ) async -> Bool {
        let command: SessionCommand.Action
        if let revision {
            command = .controlTimer(exerciseID: exerciseID, number: number, expectedRevision: revision, action: action)
        } else if action == .complete {
            command = .logCurrentSet(exerciseID: exerciseID, number: number)
        } else {
            await refresh()
            return false
        }
        let result = try? apply(.init(sessionID: sessionID, action: command))
        await refresh()
        guard result == .applied else { return false }
        // iOS may suspend the intent on return. Publish the end of preparation first.
        if action == .start || action == .resume,
            let workout = try? load(), workout.id == sessionID,
            let start = workout.timer?.exerciseStart
        {
            let remaining = start.timeIntervalSince(clock.now)
            if remaining > 0 && remaining <= 3 {
                await wait(remaining)
                await refresh()
            }
        }
        return true
    }
}
