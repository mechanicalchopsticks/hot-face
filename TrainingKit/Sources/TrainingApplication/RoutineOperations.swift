import Foundation
import TrainingDomain

public protocol RoutineManaging {
    func gymCatalog() throws -> GymCatalog
    func editableRoutines(in gymID: UUID) throws -> [ManualRoutine]
    func archivedRoutines(in gymID: UUID) throws -> [ManualRoutine]
    func activeRoutine() throws -> ManualRoutine?
    func loadHistory(in gymID: UUID) throws -> GymLoadHistory
    func saveRoutine(_ draft: ManualRoutine, at date: Date) throws
    func archiveRoutine(_ routine: ManualRoutine) throws
    func currentCycle(for routineID: UUID) throws -> RoutineCycle
    func skipDay(_ dayID: UUID, in cycleID: UUID) throws -> RoutineCycle
    func reorderDays(in cycleID: UUID, to orderedDayIDs: [UUID], keepForFutureCycles: Bool) throws -> RoutineCycle
}

public struct RoutineList {
    public let gym: GymProfile
    public let editable: [ManualRoutine]
    public let archived: [ManualRoutine]
}

public struct RoutineOperations {
    private let clock: any WorkoutClock
    private let open: () throws -> any RoutineManaging

    public init(clock: any WorkoutClock, open: @escaping () throws -> any RoutineManaging) {
        self.clock = clock
        self.open = open
    }

    public func list() throws -> RoutineList? {
        let store = try open()
        let catalog = try store.gymCatalog()
        guard let gym = catalog.gyms.first(where: { $0.id == catalog.activeGymID }) else { return nil }
        return try RoutineList(
            gym: gym, editable: store.editableRoutines(in: gym.id), archived: store.archivedRoutines(in: gym.id))
    }

    public func activeCycle() throws -> (routine: ManualRoutine, cycle: RoutineCycle)? {
        let store = try open()
        guard let routine = try store.activeRoutine() else { return nil }
        return try (routine, store.currentCycle(for: routine.id))
    }

    public func skipDay(_ dayID: UUID, in cycleID: UUID) throws -> RoutineCycle {
        try open().skipDay(dayID, in: cycleID)
    }

    public func reorderDays(in cycleID: UUID, to ids: [UUID], keepForFutureCycles: Bool = false) throws -> RoutineCycle
    {
        try open().reorderDays(in: cycleID, to: ids, keepForFutureCycles: keepForFutureCycles)
    }

    public func history(in gymID: UUID) throws -> GymLoadHistory { try open().loadHistory(in: gymID) }
    public func save(_ draft: ManualRoutine) throws { try open().saveRoutine(draft, at: clock.now) }
    public func archive(_ routine: ManualRoutine) throws { try open().archiveRoutine(routine) }
}
