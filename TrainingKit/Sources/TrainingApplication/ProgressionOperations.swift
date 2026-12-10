import Foundation
import TrainingDomain

public enum WeightSuggestionError: Error {
    case suggestionChanged, invalidAdjustment
}

public typealias ProgressionOffer = (advice: ProgressionAdvice, loads: [ExerciseLoad])

public protocol ProgressionManaging {
    func progressionOffer(routineID: UUID, exerciseID: UUID, mode: WeightProgressionMode) throws -> ProgressionOffer?
    func progressionOffer(
        routineID: UUID, exerciseID: UUID, sessionID: UUID, clock: any WorkoutClock, mode: WeightProgressionMode
    ) throws -> ProgressionOffer?
    func acceptProgressionSuggestion(
        _ suggestion: WeightSuggestion, load: ExerciseLoad, repetitions: Int, routineID: UUID, exerciseID: UUID,
        sessionID: UUID?, clock: any WorkoutClock, mode: WeightProgressionMode
    ) throws
}

public struct ProgressionOperations {
    private let clock: any WorkoutClock
    private let open: () throws -> any ProgressionManaging

    public init(clock: any WorkoutClock, open: @escaping () throws -> any ProgressionManaging) {
        self.clock = clock
        self.open = open
    }

    public func offer(
        routineID: UUID, exerciseID: UUID, sessionID: UUID? = nil, mode: WeightProgressionMode
    ) throws -> ProgressionOffer? {
        let store = try open()
        if let sessionID {
            return try store.progressionOffer(
                routineID: routineID, exerciseID: exerciseID, sessionID: sessionID, clock: clock, mode: mode)
        }
        return try store.progressionOffer(routineID: routineID, exerciseID: exerciseID, mode: mode)
    }

    public func accept(
        _ suggestion: WeightSuggestion, load: ExerciseLoad, repetitions: Int, routineID: UUID, exerciseID: UUID,
        sessionID: UUID? = nil, mode: WeightProgressionMode
    ) throws {
        try open().acceptProgressionSuggestion(
            suggestion, load: load, repetitions: repetitions, routineID: routineID, exerciseID: exerciseID,
            sessionID: sessionID, clock: clock, mode: mode)
    }
}
