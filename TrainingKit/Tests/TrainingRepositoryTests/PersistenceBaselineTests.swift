import Foundation
import SwiftData
import Testing
import TrainingApplication
import TrainingDomain
import TrainingRepositories

private struct BaselineClock: WorkoutClock {
    let now = Date(timeIntervalSinceReferenceDate: 100)
}

private struct Samples {
    var durations: [Duration] = []

    func report(_ name: String) {
        let sorted = durations.sorted()
        func milliseconds(_ percentile: Double) -> String {
            let rank = Int(ceil(percentile * Double(sorted.count)))
            let value = sorted[rank - 1].components
            let ms = Double(value.seconds) * 1000 + Double(value.attoseconds) / 1e15
            return String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), ms)
        }
        print("\(name) n=\(sorted.count) median_ms=\(milliseconds(0.5)) p95_ms=\(milliseconds(0.95))")
    }
}

// Isolate timing from normal test runs and keep correctness independent of machine speed.
@Test(.enabled(if: ProcessInfo.processInfo.environment["HOTFACE_MEASURE_STORAGE"] == "1"))
func measurePersistenceBaseline() async throws {
    var cold = Samples()
    var reads = Samples()
    var writes = Samples()
    var pairs = Samples()
    let clock = BaselineClock()
    let files = FileManager.default
    for _ in 0..<30 {
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: directory) }
        let store = CoordinatedModelStore(trainingDirectory: directory)
        let opening = ContinuousClock.now
        let empty = try store.openWorkout(clock: clock)
        cold.durations.append(opening.duration(to: .now))
        try #require(empty == nil)

        let gymID = try #require(try store.createGym(name: "Baseline").activeGymID)
        let exercise = ExercisePrescription(name: "Row", sets: 4, segments: [.repetitions(8)])
        let day = RoutineDay(name: "Day", exercises: [exercise])
        var routine = ManualRoutine(gymID: gymID)
        routine.plan = RoutinePlan(name: "Plan", days: [day])
        try store.saveRoutine(routine, at: clock.now)
        let sessionID = UUID()
        let start = SessionCommand.Action.start(routineID: routine.id, gymID: gymID, dayID: day.id, cycleID: nil)
        _ = try store.apply(SessionCommand(sessionID: sessionID, action: start), clock: clock)

        for _ in 0..<10 {
            let reading = ContinuousClock.now
            let workout = try store.openWorkout(clock: clock)
            reads.durations.append(reading.duration(to: .now))
            try #require(workout?.id == sessionID && workout?.nextSet?.number == 1)
        }

        let commands = (1...3).map { number in
            SessionCommand(
                sessionID: sessionID,
                action: .completeSet(
                    exerciseID: exercise.id, number: number, performance: .init(asPrescribed: exercise)))
        }
        let writing = ContinuousClock.now
        let result = try store.apply(commands[0], clock: clock)
        writes.durations.append(writing.duration(to: .now))
        try #require(result == .applied)

        let racing = ContinuousClock.now
        let applied = try await withThrowingTaskGroup(of: SessionCommandResult.self) { group in
            for command in commands.dropFirst() {
                group.addTask {
                    try CoordinatedModelStore(trainingDirectory: directory).apply(command, clock: clock)
                }
            }
            return try await group.reduce(into: []) { $0.append($1) }
        }
        pairs.durations.append(racing.duration(to: .now))
        try #require(applied == [.applied, .applied])

        let reopened = CoordinatedModelStore(trainingDirectory: directory)
        let next = try reopened.openWorkout(clock: clock)
        try #require(next?.nextSet?.number == 4)
        for command in commands {
            let replay = try reopened.apply(command, clock: clock)
            try #require(replay == .alreadyApplied)
        }
        let numbers = try reopened.withContext { context in
            try context.fetch(FetchDescriptor<TrainingSchemaV1.PerformedSet>()).map(\.number)
        }
        try #require(numbers.sorted() == [1, 2, 3])
    }
    cold.report("cold-open")
    reads.report("workout-read")
    writes.report("set-write")
    pairs.report("two-writers")
}
