import TrainingDomain

/// Reading reconciles elapsed timers and can finish the session.
public protocol OpenWorkoutReading {
    func openWorkout(clock: (any WorkoutClock)?) throws -> OpenWorkout?
}

public protocol SessionCommandApplying {
    func apply(_ command: SessionCommand, clock: any WorkoutClock) throws -> SessionCommandResult
}

public enum SessionCommandResult: Equatable, Sendable {
    case applied, alreadyApplied
}

public enum SessionCommandError: Error, Equatable {
    case conflictingIdentifier, sessionAlreadyOpen, sessionNotFound, sessionClosed
    case missingRoutine, missingGym, missingCycle, dayUnavailable
    case unknownExercise, skippedExercise, invalidSetNumber, conflictingSet
    case exerciseNotStarted, conflictingRating, missingEquipment
    case invalidTimerTransition
    case restUnavailable
}
