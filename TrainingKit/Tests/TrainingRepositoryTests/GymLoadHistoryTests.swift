import Foundation
import Testing
import TrainingApplication
import TrainingDomain
import TrainingRepositories

private struct HistoryClock: WorkoutClock {
    let now: Date
}

struct GymLoadHistoryTests {
    @Test func progressGroupsOnlyConsecutiveEqualSetsWithinTheSameExerciseAndLocalDay() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CoordinatedModelStore(trainingDirectory: directory)
        let gym = try #require(store.createGym(name: "Gym").activeGymID)
        let exercise = ExercisePrescription(name: "Row", sets: 6, segments: [.repetitions(10)])
        let day = RoutineDay(name: "Workout", exercises: [exercise])
        var routine = ManualRoutine(gymID: gym)
        routine.plan = RoutinePlan(name: "Strength", days: [day])
        try store.saveRoutine(routine)
        func record(_ performances: [SetPerformance], startingAt seconds: Int) throws {
            let session = UUID()
            func apply(_ action: SessionCommand.Action, after offset: Int) throws {
                _ = try store.apply(
                    SessionCommand(sessionID: session, action: action),
                    clock: HistoryClock(now: Date(timeIntervalSince1970: Double(seconds + offset))))
            }
            try apply(.start(routineID: routine.id, gymID: gym, dayID: day.id, cycleID: nil), after: 0)
            for (index, performance) in performances.enumerated() {
                try apply(
                    .completeSet(exerciseID: exercise.id, number: index + 1, performance: performance), after: index + 1
                )
            }
            try apply(.finish, after: performances.count + 1)
        }
        let normal = SetPerformance(
            segments: [.repetitions(10)],
            load: ExerciseLoad(amount: 40, unit: .kg, representation: .combined, implementCount: 1))
        var lighter = normal
        lighter.load?.amount = 35
        var fewer = normal
        fewer.segments = [.repetitions(8)]
        var partial = fewer
        partial.isPartial = true
        try record([normal, normal, lighter, fewer, partial, normal], startingAt: 100)
        try record([normal, normal, normal], startingAt: 200)
        try record([normal, normal], startingAt: 21_598)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: -21_600))
        let progress = try #require(store.workoutHistory().progress.first)
        let days = progress.days(in: calendar)
        #expect(days.count == 2)
        #expect(days[0].exercises[0].runs.map { $0.first.number } == [2])
        let earlier = days[1].exercises
        #expect(earlier.count == 3)
        #expect(earlier.map { $0.runs.map(\.lastNumber) } == [[1], [3], [2, 3, 4, 5, 6]])
        #expect(earlier[2].runs.map { $0.first.number } == [1, 3, 4, 5, 6])
    }

    @Test func findsTheLastPerformedWeightAcrossArchivedRoutines() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CoordinatedModelStore(trainingDirectory: directory)
        let gym = try #require(store.createGym(name: "A").activeGymID)
        let other = try #require(store.createGym(name: "B").gyms.first { $0.id != gym }?.id)

        func record(
            in gymID: UUID, name: String, weights: [Decimal?], at time: TimeInterval, equipmentID: UUID? = nil,
            segments: [ExerciseSegment] = [.repetitions(6)]
        )
            throws
        {
            var exercise = ExercisePrescription(name: name, segments: Array(repeating: .repetitions(7), count: 3))
            exercise.equipmentID = equipmentID
            exercise.instructions = "Slow return"
            exercise.station = "12"
            let day = RoutineDay(name: "A", exercises: [exercise])
            var routine = ManualRoutine(gymID: gymID)
            routine.plan = RoutinePlan(name: "Strength", days: [day])
            try store.saveRoutine(routine)
            let session = UUID()
            func apply(_ action: SessionCommand.Action, offset: Int = 0) throws {
                _ = try store.apply(
                    SessionCommand(sessionID: session, action: action),
                    clock: HistoryClock(now: Date(timeIntervalSinceReferenceDate: time + Double(offset))))
            }
            try apply(.start(routineID: routine.id, gymID: gymID, dayID: day.id, cycleID: nil))
            for (index, amount) in weights.enumerated() {
                let load = amount.map {
                    ExerciseLoad(amount: $0, unit: .kg, representation: .combined, implementCount: 1)
                }
                try apply(
                    .completeSet(
                        exerciseID: exercise.id, number: index + 1,
                        performance: SetPerformance(segments: segments, load: load)), offset: index + 1)
            }
            if weights.isEmpty { try apply(.skip(exerciseID: exercise.id)) }
            try apply(.finish, offset: weights.count + 1)
        }

        let equipment = try #require(store.gymCatalog().gyms.first { $0.id == gym }?.genericEquipment.first)
        try record(
            in: gym, name: "Curl", weights: [25], at: 10, equipmentID: equipment.id,
            segments: Array(repeating: .repetitions(7), count: 3))
        try record(in: gym, name: "Curl", weights: [30, 35, nil], at: 20)
        try record(in: gym, name: "Curl", weights: [], at: 30)
        try record(in: gym, name: "Press", weights: [5, 0], at: 40)
        _ = try store.selectGym(other)
        try record(in: other, name: "Curl", weights: [40], at: 50)
        try record(in: other, name: "Row", weights: [10], at: 60, segments: [.repetitions(50), .toFailure])

        let workouts = try store.workoutHistory()
        #expect(workouts.sessions.count == 6 && workouts.sessions.allSatisfy(\.partial))
        #expect(workouts.sessions.first?.duration == 2)
        let curlGroups = workouts.progress.filter { $0.id.name == "Curl" && $0.id.unit == .kg }
        #expect(curlGroups.count == 3)
        #expect(curlGroups.first { $0.id.gymID == gym && $0.id.equipmentID == nil }?.heaviestLoad?.amount == 35)
        #expect(curlGroups.first { $0.id.equipmentID == equipment.id }?.heaviestLoad?.amount == 25)
        #expect(curlGroups.first { $0.id.gymID == other }?.heaviestLoad?.amount == 40)
        #expect(curlGroups.first { $0.id.equipmentID == equipment.id }?.mostRepetitions == 21)
        #expect(workouts.progress.first { $0.id.name == "Row" }?.mostRepetitions == nil)
        let history = try CoordinatedModelStore(trainingDirectory: directory).loadHistory(in: gym)
        let curl = try #require(history[" curl "])
        #expect(curl.load.amount == 35 && curl.load.unit == .kg)
        #expect(curl.performedAt == Date(timeIntervalSinceReferenceDate: 22))
        #expect(curl.exercise.sets == 4 && curl.exercise.segments == Array(repeating: .repetitions(7), count: 3))
        #expect(curl.station == "12" && curl.exercise.instructions == "Slow return")
        #expect(history["Press"]?.load.amount == 0)
        #expect(history["Row"] == nil)

        var exercise = ExercisePrescription(name: "Curl", sets: 3, segments: [.repetitions(8)])
        let suggestion = try #require(history.suggestion(for: exercise))
        #expect(exercise.load == .undefined)
        #expect(suggestion.confirmed(amount: 35) == .confirmed(curl.load))
        exercise.load = suggestion.confirmed(amount: 30)
        #expect(
            exercise.load
                == .confirmed(ExerciseLoad(amount: 30, unit: .kg, representation: .combined, implementCount: 1)))
        let copied = RoutinePlan(name: "Copy", days: [RoutineDay(name: "Day", exercises: [exercise])])
            .copiedForNewRoutine()
        let copiedExercise = try #require(copied.days.first?.exercises.first)
        #expect(history.suggestion(for: copiedExercise) == nil && copiedExercise.load == exercise.load)
    }
}
