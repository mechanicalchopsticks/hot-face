import Foundation
import SwiftData
import Testing
import TrainingApplication
import TrainingDomain

@testable import TrainingRepositories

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

#if HOTFACE_STORAGE_TIMING
    // The two writer tasks can report to the same collector concurrently.
    private final class PhaseSamples: @unchecked Sendable {
        private let lock = NSLock()
        private var wait = Samples()
        private var container = Samples()
        private var operation = Samples()

        func record(_ w: Duration, _ c: Duration, _ o: Duration) {
            lock.withLock {
                wait.durations.append(w)
                container.durations.append(c)
                operation.durations.append(o)
            }
        }

        func report(_ name: String, expectedCount: Int) throws {
            try lock.withLock {
                try #require(wait.durations.count == expectedCount)
                wait.report("\(name).coordination")
                container.report("\(name).container")
                operation.report("\(name).operation")
            }
        }
    }
#endif

// Isolate timing from normal test runs and keep correctness independent of machine speed.
@Test(.enabled(if: ProcessInfo.processInfo.environment["HOTFACE_MEASURE_STORAGE"] == "1"))
func measurePersistenceBaseline() async throws {
    var cold = Samples()
    var reads = Samples()
    var writes = Samples()
    var pairs = Samples()
    #if HOTFACE_STORAGE_TIMING
        let coldPhases = PhaseSamples()
        let readPhases = PhaseSamples()
        let writePhases = PhaseSamples()
        let writerPhases = PhaseSamples()
    #endif
    let clock = BaselineClock()
    let files = FileManager.default
    for _ in 0..<30 {
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: directory) }
        #if HOTFACE_STORAGE_TIMING
            var store = CoordinatedModelStore(trainingDirectory: directory)
            store.recordTiming = coldPhases.record
        #else
            let store = CoordinatedModelStore(trainingDirectory: directory)
        #endif
        let opening = ContinuousClock.now
        let empty = try store.openWorkout(clock: clock)
        cold.durations.append(opening.duration(to: .now))
        try #require(empty == nil)
        #if HOTFACE_STORAGE_TIMING
            store.recordTiming = nil
        #endif

        let gymID = try #require(try store.createGym(name: "Baseline").activeGymID)
        let exercise = ExercisePrescription(name: "Row", sets: 4, segments: [.repetitions(8)])
        let day = RoutineDay(name: "Day", exercises: [exercise])
        var routine = ManualRoutine(gymID: gymID)
        routine.plan = RoutinePlan(name: "Plan", days: [day])
        try store.saveRoutine(routine, at: clock.now)
        let sessionID = UUID()
        let start = SessionCommand.Action.start(routineID: routine.id, gymID: gymID, dayID: day.id, cycleID: nil)
        let startCommand = SessionCommand(sessionID: sessionID, action: start)
        _ = try store.apply(startCommand, clock: clock)

        #if HOTFACE_STORAGE_TIMING
            store.recordTiming = readPhases.record
        #endif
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
        #if HOTFACE_STORAGE_TIMING
            store.recordTiming = writePhases.record
        #endif
        let writing = ContinuousClock.now
        let result = try store.apply(commands[0], clock: clock)
        writes.durations.append(writing.duration(to: .now))
        try #require(result == .applied)

        let racing = ContinuousClock.now
        let applied = try await withThrowingTaskGroup(of: SessionCommandResult.self) { group in
            for command in commands.dropFirst() {
                group.addTask {
                    #if HOTFACE_STORAGE_TIMING
                        var writer = CoordinatedModelStore(trainingDirectory: directory)
                        writer.recordTiming = writerPhases.record
                    #else
                        let writer = CoordinatedModelStore(trainingDirectory: directory)
                    #endif
                    return try writer.apply(command, clock: clock)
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
        let (numbers, receiptIDs) = try reopened.withContext { context in
            let numbers = try context.fetch(FetchDescriptor<TrainingSchemaV1.PerformedSet>()).map(\.number)
            let receipts = try context.fetch(FetchDescriptor<TrainingSchemaV1.CommandReceipt>()).map(\.id)
            return (numbers, receipts)
        }
        try #require(numbers.sorted() == [1, 2, 3])
        try #require(receiptIDs.count == 4)
        try #require(Set(receiptIDs) == Set(([startCommand] + commands).map(\.id)))
    }
    cold.report("cold-open")
    reads.report("workout-read")
    writes.report("set-write")
    pairs.report("two-writers")
    #if HOTFACE_STORAGE_TIMING
        try coldPhases.report("cold-open", expectedCount: cold.durations.count)
        try readPhases.report("workout-read", expectedCount: reads.durations.count)
        try writePhases.report("set-write", expectedCount: writes.durations.count)
        try writerPhases.report("paired-writer", expectedCount: 2 * pairs.durations.count)
    #endif
}

#if HOTFACE_STORAGE_TIMING
    // Launch the same Release test in two macOS processes to exercise the file coordinator.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["HOTFACE_STORAGE_PROCESS_DIR"] != nil))
    func measurePersistenceProcessReads() async throws {
        let environment = ProcessInfo.processInfo.environment
        let directory = URL(fileURLWithPath: try #require(environment["HOTFACE_STORAGE_PROCESS_DIR"]))
        let role = try #require(environment["HOTFACE_STORAGE_PROCESS_ROLE"])
        try #require(["solo", "a", "b"].contains(role))
        let clock = BaselineClock()
        var store = CoordinatedModelStore(trainingDirectory: directory)
        let empty = try store.openWorkout(clock: clock)
        try #require(empty == nil)
        if role != "solo" {
            let peer = directory.appendingPathComponent(role == "a" ? "b.ready" : "a.ready")
            try Data().write(to: directory.appendingPathComponent("\(role).ready"), options: .withoutOverwriting)
            let deadline = ContinuousClock.now + .seconds(30)
            while !FileManager.default.fileExists(atPath: peer.path) {
                try #require(ContinuousClock.now < deadline, "Timed out waiting for the peer reader")
                try await Task.sleep(for: .milliseconds(1))
            }
        }
        let phases = PhaseSamples()
        store.recordTiming = phases.record
        var total = Samples()
        for _ in 0..<300 {
            let start = ContinuousClock.now
            let workout = try store.openWorkout(clock: clock)
            total.durations.append(start.duration(to: .now))
            try #require(workout == nil)
        }
        let reopened = CoordinatedModelStore(trainingDirectory: directory)
        let (sets, receipts) = try reopened.withContext { context in
            (
                try context.fetchCount(FetchDescriptor<TrainingSchemaV1.PerformedSet>()),
                try context.fetchCount(FetchDescriptor<TrainingSchemaV1.CommandReceipt>())
            )
        }
        try #require(sets == 0 && receipts == 0)
        total.report("process-read.\(role)")
        try phases.report("process-read.\(role)", expectedCount: 300)
    }
#endif
