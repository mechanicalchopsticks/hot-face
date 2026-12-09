import Foundation
import Observation
import TrainingApplication

@MainActor @Observable
public final class RoutinesModel {
    public let operations: RoutineOperations
    public private(set) var list: RoutineList?
    public private(set) var loadFailed = false
    public var archiveCandidate: ManualRoutine?
    public var archiveFailed = false
    public var openSessionID: UUID?
    public var draft: ManualRoutine?

    public init(operations: RoutineOperations) { self.operations = operations }

    public func reload() {
        do {
            let updated = try operations.list()
            if updated?.gym.id != list?.gym.id {
                draft = nil
                archiveCandidate = nil
                openSessionID = nil
            }
            list = updated
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }

    public func archive(_ routine: ManualRoutine) {
        do {
            try operations.archive(routine)
            reload()
        } catch RoutineEditorError.openSession(let id) { openSessionID = id } catch { archiveFailed = true }
    }
}
