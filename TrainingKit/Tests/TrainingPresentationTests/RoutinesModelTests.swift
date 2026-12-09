import Foundation
import Testing
import TrainingApplication
import TrainingDomain
import TrainingPresentation
import TrainingRepositories

private struct RoutineClock: WorkoutClock {
    let now = Date(timeIntervalSinceReferenceDate: 1234)
}

@MainActor
private final class RoutineFixture {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    var store: CoordinatedModelStore { CoordinatedModelStore(trainingDirectory: directory) }
    var operations: RoutineOperations {
        RoutineOperations(clock: RoutineClock()) { [directory] in CoordinatedModelStore(trainingDirectory: directory) }
    }
    let gymID: UUID
    init() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        gymID = try #require(try CoordinatedModelStore(trainingDirectory: directory).createGym(name: "A").activeGymID)
    }
    deinit { try? FileManager.default.removeItem(at: directory) }

    func routine(in gym: UUID) -> ManualRoutine {
        var routine = ManualRoutine(gymID: gym)
        routine.plan = RoutinePlan(
            name: "Plan",
            days: ["One", "Two"].map {
                RoutineDay(name: $0, exercises: [.init(name: "Row", sets: 2, segments: [.repetitions(10)])])
            })
        return routine
    }
}

@MainActor
struct RoutinesModelTests {
    @Test func cyclesAndCopiesSurviveReopening() throws {
        let f = try RoutineFixture()
        let model = RoutinesModel(operations: f.operations)
        let original = f.routine(in: f.gymID)
        try model.operations.save(original)
        let cycle = try #require(try f.operations.activeCycle()?.cycle)
        let ids = cycle.availableDayIDs
        _ = try f.operations.reorderDays(in: cycle.id, to: ids.reversed())
        _ = try f.operations.skipDay(ids[1], in: cycle.id)
        let resumed = try #require(try f.operations.activeCycle())
        #expect(resumed.cycle.id == cycle.id)
        #expect(resumed.cycle.availableDayIDs == [ids[0]])
        _ = try f.operations.skipDay(ids[0], in: cycle.id)
        let next = try #require(try f.operations.activeCycle()?.cycle)
        #expect(next.id != cycle.id)
        #expect(next.availableDayIDs == ids)
        model.reload()
        let copy = try #require(model.list?.editable.first).copy()
        #expect(copy.plan.days.first?.id != ids.first)
        try model.operations.save(copy)
        model.reload()
        #expect(model.list?.archived.map(\.id) == [original.id])
        let saved = try #require(model.list?.editable.first)
        #expect(saved.id == copy.id)
        model.archive(saved)
        #expect(model.list?.archived.count == 2)
        #expect(try f.operations.activeCycle() == nil)
    }

    @Test func switchingGymsClearsDraftAndScopesBothLists() throws {
        let f = try RoutineFixture()
        let model = RoutinesModel(operations: f.operations)
        let other = try #require(try f.store.createGym(name: "B").gyms.first { $0.id != f.gymID })
        let original = f.routine(in: f.gymID)
        try f.operations.save(original)
        model.reload()
        model.draft = model.list?.editable.first
        model.archiveCandidate = model.draft
        _ = try f.store.selectGym(other.id)
        let away = f.routine(in: other.id)
        try f.operations.save(away)
        model.reload()
        #expect(model.draft == nil && model.archiveCandidate == nil)
        #expect(model.list?.editable.map(\.id) == [away.id])
        #expect(model.list?.archived.isEmpty == true)
        _ = try f.store.selectGym(f.gymID)
        model.reload()
        #expect(model.list?.editable.isEmpty == true)
        #expect(model.list?.archived.map(\.id) == [original.id])
    }
}

extension RoutinesModelTests {
    @Test func cancellingNestedEditsLeavesTheStoredPlanUntouched() throws {
        let f = try RoutineFixture()
        try f.operations.save(f.routine(in: f.gymID))
        let original = try #require(try f.operations.list()?.editable.first)
        var editor = RoutineEditorState(draft: original, operations: f.operations)
        editor.draft.plan.name = "  Unfinished  "
        editor.addDay(named: "Extra")
        let dayID = try #require(editor.draft.plan.days.last?.id)
        editor.addExercise(to: dayID)
        let exercise = try #require(editor.draft.plan.days.last?.exercises.first)
        #expect(editor.path == [.day(dayID), .exercise(day: dayID, exercise: exercise.id)])
        #expect(editor.draft.plan.name == "  Unfinished  ")
        let reopened = try #require(try f.operations.list()?.editable.first)
        #expect(reopened.plan == original.plan)
        #expect(reopened.revision == original.revision)
    }

    @Test func groupNamesKeepFirstSpellingAndOrder() {
        var day = RoutineDay(
            name: "Day",
            exercises: ["A", "B", "C"].map {
                ExercisePrescription(name: $0, segments: [.repetitions(8)])
            })
        var state = ExerciseEditorState()
        for (index, name) in [" Legs ", "Core", "legs"].enumerated() {
            state.beginGroup()
            #expect(state.groupName.isEmpty)
            state.groupName = name
            state.saveGroup(for: day.exercises[index].id, in: &day)
        }
        #expect(day.groupNames == ["Legs", "Core"])
        #expect(day.exercises.map(\.group) == ["Legs", "Core", "Legs"])
    }

    @Test func changingDumbbellCountPreservesEstimatedLoadPerImplement() {
        let equipment = EquipmentDescription(name: "Pair", kind: .dumbbell, unit: .kg)
        var load = PrescribedLoad.estimated(
            .init(amount: 12.5, unit: .kg, representation: .perImplement, implementCount: 1))
        var editor = ExerciseLoadEditorState(load: load, equipment: equipment)
        editor.changeRepresentation(.combined, load: &load)
        editor.changeCount(2, load: &load)
        #expect(load == .estimated(.init(amount: 25, unit: .kg, representation: .combined, implementCount: 2)))
        editor.changeRepresentation(.perImplement, load: &load)
        #expect(load.value?.amount == 12.5)
    }

    @Test func savingThePlanAndAdjustingTheOpenSessionAreIndependent() throws {
        let f = try RoutineFixture()
        try f.operations.save(f.routine(in: f.gymID))
        let saved = try #require(try f.operations.list()?.editable.first)
        let workouts = WorkoutOperations(clock: RoutineClock()) { f.store }
        let sessionID = UUID()
        _ = try workouts.start(
            sessionID: sessionID, routineID: saved.id, gymID: f.gymID, dayID: saved.plan.days[0].id, cycleID: nil)
        let initial = try #require(try workouts.load())
        var editor = RoutineEditorState(draft: saved, operations: f.operations)
        editor.draft.plan.days[0].exercises[0].segments = [.repetitions(12)]
        try editor.save()
        let unchanged = try #require(try workouts.load())
        #expect(unchanged.id == sessionID)
        #expect(unchanged.prescription == initial.prescription)
        let presentation = WorkoutPresentation(
            operations: workouts, clock: RoutineClock(), open: { f.store }, effect: { _ in })
        let session = WorkoutSessionModel(presentation: presentation, workout: unchanged)
        try session.apply(
            .adjust(
                exerciseID: saved.plan.days[0].exercises[0].id, sets: 2, segments: [.repetitions(6)], load: .undefined,
                saveAsUsual: false))
        #expect(try workouts.load()?.prescription.day.exercises.first?.segments == [.repetitions(6)])
        #expect(try f.operations.list()?.editable.first?.plan == editor.draft.plan)
    }
}
