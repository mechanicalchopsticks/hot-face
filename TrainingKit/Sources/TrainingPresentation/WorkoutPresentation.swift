import Foundation
import TrainingApplication
import TrainingDomain
import TrainingRepositories

public enum WorkoutEffect {
    case schedule([WorkoutTimingCue])
    case refresh(start: UUID? = nil)
    case showActivity(UUID)
    case republish(UUID)
    case requestSounds
    case beginHealth(UUID)
    case hide(UUID)
}

@MainActor
public struct WorkoutPresentation {
    let operations: WorkoutOperations
    let progression: ProgressionOperations
    let clock: any WorkoutClock
    let open: () throws -> CoordinatedModelStore
    let effect: (WorkoutEffect) -> Void

    public init(
        operations: WorkoutOperations, clock: any WorkoutClock, open: @escaping () throws -> CoordinatedModelStore,
        effect: @escaping (WorkoutEffect) -> Void
    ) {
        self.operations = operations
        self.progression = ProgressionOperations(clock: clock, open: open)
        self.clock = clock
        self.open = open
        self.effect = effect
    }

    func discard(_ id: UUID) throws {
        try operations.apply(.init(sessionID: id, action: .discard)) {
            effect(.schedule([]))
            effect(.hide(id))
        }
    }

    public func plan(for workout: OpenWorkout) throws -> RoutinePlan? {
        try open().routine(id: workout.prescription.routineID)?.plan
    }

    public func acknowledge(_ id: UUID) throws {
        try open().acknowledgeWorkoutSummary(id: id)
    }

    public func rate(_ id: UUID, exerciseID: UUID, effort: Effort) throws -> WorkoutSummary {
        try operations.apply(.init(sessionID: id, action: .rateFinished(exerciseID: exerciseID, effort: effort)))
        return try open().workoutSummary(id: id)
    }
}
