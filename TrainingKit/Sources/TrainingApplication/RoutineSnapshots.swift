import Foundation
import TrainingDomain

public struct ManualRoutine: Identifiable {
    public let id: UUID
    public let gymID: UUID
    public let revision: Int
    public var plan: RoutinePlan

    public init(gymID: UUID) {
        self.id = UUID()
        self.gymID = gymID
        self.revision = 0
        self.plan = RoutinePlan(name: "", days: [])
    }

    public func copy() -> ManualRoutine {
        var draft = ManualRoutine(gymID: gymID)
        draft.plan = plan.copiedForNewRoutine()
        return draft
    }

    package init(id: UUID, gymID: UUID, revision: Int, plan: RoutinePlan) {
        self.id = id
        self.gymID = gymID
        self.revision = revision
        self.plan = plan
    }
}

public enum RoutineEditorError: Error, Equatable {
    case incompletePlan, changedRoutine
    case openSession(UUID)
}

public struct RoutineCycle: Equatable, Sendable {
    public let id: UUID
    public let routineID: UUID
    public let orderedDayIDs: [UUID]
    public let completedDayIDs: [UUID]
    public let skippedDayIDs: [UUID]

    public var availableDayIDs: [UUID] {
        orderedDayIDs.filter { !completedDayIDs.contains($0) && !skippedDayIDs.contains($0) }
    }

    public var isComplete: Bool { availableDayIDs.isEmpty }

    package init(id: UUID, routineID: UUID, orderedDayIDs: [UUID], completedDayIDs: [UUID], skippedDayIDs: [UUID]) {
        self.id = id
        self.routineID = routineID
        self.orderedDayIDs = orderedDayIDs
        self.completedDayIDs = completedDayIDs
        self.skippedDayIDs = skippedDayIDs
    }
}
