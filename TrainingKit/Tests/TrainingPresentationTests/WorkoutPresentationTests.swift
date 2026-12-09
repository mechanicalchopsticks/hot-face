import Foundation
import Testing
import TrainingApplication
import TrainingDomain
import TrainingPresentation
import TrainingRepositories

private final class Clock: WorkoutClock, @unchecked Sendable {
    private let lock = NSLock()
    private var date = Date(timeIntervalSinceReferenceDate: 100)
    var now: Date { lock.withLock { date } }
    func advance(_ seconds: TimeInterval) { lock.withLock { date.addTimeInterval(seconds) } }
}

@MainActor
private final class Fixture {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let clock = Clock()
    let day: RoutineDay
    var effects: [WorkoutEffect] = []
    var store: CoordinatedModelStore { CoordinatedModelStore(trainingDirectory: directory) }
    lazy var presentation = WorkoutPresentation(
        operations: WorkoutOperations(clock: clock) { [unowned self] in store }, clock: clock,
        open: { [unowned self] in store }, effect: { [unowned self] in effects.append($0) })
    lazy var train = TrainingFeatureModel(presentation: presentation)

    init(timed: Bool = false) throws {
        day = RoutineDay(
            name: "Day", exercises: [.init(name: "Row", sets: 2, segments: [timed ? .seconds(10) : .repetitions(10)])])
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let gymID = try #require(store.createGym(name: "Gym").activeGymID)
        var routine = ManualRoutine(gymID: gymID)
        routine.plan = RoutinePlan(name: "Plan", days: [day])
        try store.saveRoutine(routine)
        train.reload()
    }

    deinit { try? FileManager.default.removeItem(at: directory) }
}

@MainActor
struct WorkoutPresentationTests {
    @Test func selectionStartAndRecovery() throws {
        let f = try Fixture()
        #expect(f.train.active?.plan.days.first?.id == f.day.id)
        #expect(f.train.cycle?.availableDayIDs == [f.day.id])
        f.train.start(day: RoutineDay(name: "Removed", exercises: []))
        #expect(f.train.startError == .invalidSelection)
        #expect(try f.store.openWorkout() == nil)
        f.train.start(day: f.day)
        #expect(f.train.startError == nil)
        let id = try #require(f.train.openWorkout?.id)
        let recovered = TrainingFeatureModel(presentation: f.presentation)
        recovered.reload()
        #expect(recovered.active == nil)
        #expect(recovered.resume()?.id == id)
        #expect(
            f.effects.filter {
                if case .refresh(start: id) = $0 { return true }
                return false
            }.count == 1)
    }

    @Test(arguments: [true, false]) func closeThenFinishOrDiscard(finish: Bool) throws {
        let f = try Fixture()
        f.train.start(day: f.day)
        let workout = try #require(f.train.resume())
        f.train.close()
        #expect(try f.store.openWorkout()?.id == workout.id)
        #expect(f.train.openWorkout?.id == workout.id)
        if finish {
            f.train.finish()
            #expect(f.train.summary?.id == workout.id)
        } else {
            try f.train.discard(workout.id)
            #expect(f.train.summary == nil)
            #expect(try f.store.pendingWorkoutSummary() == nil)
        }
        #expect(f.train.resume() == nil)
        #expect(try f.store.openWorkout() == nil)
    }

    @Test func refreshReconcilesExternalSetExpiredRestAndSummary() throws {
        let f = try Fixture()
        f.train.start(day: f.day)
        let initial = try #require(f.train.resume())
        let session = WorkoutSessionModel(presentation: f.presentation, workout: initial)
        let exercise = try #require(initial.nextSet?.exercise.id)
        let operations = WorkoutOperations(clock: f.clock) { f.store }
        try operations.apply(.init(sessionID: initial.id, action: .logCurrentSet(exerciseID: exercise, number: 1)))
        session.refresh(startActivity: true)
        let rest = try #require(session.workout.activeRest(at: f.clock.now))
        #expect(session.workout.nextSet?.number == 2)
        f.clock.advance(rest.endsAt.timeIntervalSince(f.clock.now))
        session.perform(.adjustRest(setID: rest.id, adjustment: .end))
        #expect(session.failure == nil)
        #expect(session.workout.reconciledAt == rest.endsAt)
        #expect(session.workout.nextBoundary == nil)
        session.perform(.logCurrentSet(exerciseID: exercise, number: 2))
        #expect(session.summary?.id == initial.id)
        #expect(session.summary?.exercises.first?.sets.count == 2)
        #expect(try f.store.openWorkout() == nil)
    }

    @Test func staleSnapshotsDoNotReplaceTheTimerOrPublishEffects() throws {
        let f = try Fixture(timed: true)
        f.train.start(day: f.day)
        let initial = try #require(f.train.resume())
        let set = try #require(initial.nextSet)
        let live = WorkoutSessionModel(presentation: f.presentation, workout: initial)
        live.control(.start, set: set, revision: 0)
        let revision = try #require(live.workout.timer?.revision)
        let reader = SnapshotReader(snapshot: initial)
        let operations = WorkoutOperations(clock: f.clock) { reader }
        let presentation = WorkoutPresentation(
            operations: operations, clock: f.clock, open: { f.store },
            effect: { _ in Issue.record("Stale refresh published effects") })
        let session = WorkoutSessionModel(presentation: presentation, workout: live.workout)
        session.refresh(startActivity: true)
        #expect(session.workout.timer?.revision == revision)
        let other = try Fixture()
        other.train.start(day: other.day)
        let different = try #require(other.train.resume())
        reader.snapshot = different
        session.refresh()
        #expect(session.workout.id == initial.id)
        #expect(session.summary == nil)
    }

    @Test func missingEquipmentAndReadFailureCanBeRetried() throws {
        let f = try Fixture()
        let reader = SnapshotReader(snapshot: nil)
        let operations = WorkoutOperations(clock: f.clock) { reader }
        let presentation = WorkoutPresentation(
            operations: operations, clock: f.clock, open: { f.store }, effect: { _ in })
        let train = TrainingFeatureModel(presentation: presentation)
        reader.failRead = true
        train.reload()
        #expect(train.loadFailed)
        reader.failRead = false
        train.reload()
        #expect(!train.loadFailed)
        train.start(day: f.day)
        #expect(train.startError == .missingEquipment)
        #expect(train.active != nil)
    }
}

private final class SnapshotReader: OpenWorkoutReading, SessionCommandApplying {
    var snapshot: OpenWorkout?
    var failRead = false
    init(snapshot: OpenWorkout?) { self.snapshot = snapshot }
    func openWorkout(clock: (any WorkoutClock)?) throws -> OpenWorkout? {
        if failRead { throw CocoaError(.fileReadUnknown) }
        return snapshot
    }
    func apply(_ command: SessionCommand, clock: any WorkoutClock) throws -> SessionCommandResult {
        throw SessionCommandError.missingEquipment
    }
}
