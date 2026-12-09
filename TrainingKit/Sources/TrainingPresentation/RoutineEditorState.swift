import Foundation
import TrainingApplication
import TrainingDomain

public struct RoutineEditorState {
    public enum Route: Hashable {
        case defaults
        case day(UUID)
        case exercise(day: UUID, exercise: UUID)
    }

    private let operations: RoutineOperations
    public var draft: ManualRoutine
    public var path: [Route] = []
    public private(set) var history: GymLoadHistory?
    public var historyFailed = false
    public var openSessionID: UUID?

    public init(draft: ManualRoutine, operations: RoutineOperations) {
        self.draft = draft
        self.operations = operations
    }

    public mutating func loadHistory() {
        guard draft.revision == 0 else { return }
        do { history = try operations.history(in: draft.gymID) } catch { historyFailed = true }
    }

    public mutating func addDay(named name: String) {
        let day = RoutineDay(name: name, exercises: [])
        draft.plan.days.append(day)
        path.append(.day(day.id))
    }

    public mutating func addExercise(to dayID: UUID) {
        guard let index = draft.plan.days.firstIndex(where: { $0.id == dayID }) else { return }
        let exercise = ExercisePrescription(name: "", segments: [.repetitions(10)])
        draft.plan.days[index].exercises.append(exercise)
        path.append(.exercise(day: dayID, exercise: exercise.id))
    }

    public func save() throws { try operations.save(draft) }
}

public struct ExerciseEditorState {
    public var creatingGroup = false
    public var groupName = ""

    public init() {}

    public mutating func beginGroup() {
        groupName = ""
        creatingGroup = true
    }

    public func saveGroup(for exerciseID: UUID, in day: inout RoutineDay) {
        guard !groupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        day.assignGroup(groupName, to: exerciseID)
    }
}
