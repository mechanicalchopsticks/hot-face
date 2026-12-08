import Foundation
import Testing
import TrainingApplication
import TrainingDomain

private struct FixedClock: WorkoutClock {
    let now = Date(timeIntervalSinceReferenceDate: 100)
}

private final class WorkoutFake: OpenWorkoutReading, SessionCommandApplying {
    var workout: OpenWorkout?
    var readDate: Date?
    var readError: SessionCommandError?

    func openWorkout(clock: (any WorkoutClock)?) throws -> OpenWorkout? {
        readDate = clock?.now
        if let readError { throw readError }
        return workout
    }

    func apply(_ command: SessionCommand, clock: any WorkoutClock) throws -> SessionCommandResult {
        guard command.sessionID == workout?.id else { throw SessionCommandError.sessionNotFound }
        guard case .discard = command.action else { throw SessionCommandError.invalidTimerTransition }
        workout = nil
        return .applied
    }
}

@Test func discardClearsTheProjectedWorkout() throws {
    let clock = FixedClock()
    let exercise = ExercisePrescription(name: "Row", sets: 2, segments: [.repetitions(8)])
    let day = RoutineDay(name: "Day", exercises: [exercise])
    let prescription = SessionPrescription(
        gymID: UUID(), gymName: "Gym", routineID: UUID(), routineRevision: 1,
        plan: RoutinePlan(name: "Plan", days: [day]), day: day, equipment: [])
    let fake = WorkoutFake()
    fake.workout = try OpenWorkout(
        id: UUID(), prescription: prescription, skipped: [], performedNumbers: [:], last: nil, at: clock.now)
    let loadWorkout = OpenWorkoutQuery(clock: clock) { fake }
    let writer: any SessionCommandApplying = fake
    let workout = try #require(try loadWorkout())
    #expect(fake.readDate == clock.now)
    #expect(workout.nextSet?.exercise.id == exercise.id)
    #expect(workout.nextSet?.number == 1)
    let discard = SessionCommand(sessionID: workout.id, action: .discard)
    #expect(try writer.apply(discard, clock: clock) == .applied)
    #expect(try loadWorkout() == nil)
}

@Test func failedReadsAndCommandsRemainDistinctFromAnEmptySession() throws {
    let fake = WorkoutFake()
    let clock = FixedClock()
    let loadWorkout = OpenWorkoutQuery(clock: clock) { fake }
    let writer: any SessionCommandApplying = fake
    fake.readError = .invalidTimerTransition
    #expect(throws: SessionCommandError.invalidTimerTransition) { try loadWorkout() }
    #expect(throws: SessionCommandError.sessionNotFound) {
        try writer.apply(.init(sessionID: UUID(), action: .discard), clock: clock)
    }
}

@Test func queryRetriesOpeningAfterFailure() throws {
    let fake = WorkoutFake()
    var attempts = 0
    let query = OpenWorkoutQuery(clock: FixedClock()) {
        attempts += 1
        if attempts == 1 { throw CocoaError(.fileReadNoPermission) }
        return fake
    }
    #expect(attempts == 0)
    #expect(throws: CocoaError(.fileReadNoPermission)) { try query() }
    #expect(try query() == nil)
    #expect(attempts == 2)
}
