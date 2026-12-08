import Foundation
import SwiftData

// The encoded domain values are part of the V1 disk format, including ordered days and segments.
public enum TrainingSchemaV1: VersionedSchema {
    public static let versionIdentifier = Schema.Version(1, 0, 0)
    public static var models: [any PersistentModel.Type] {
        [
            Gym.self, Routine.self, Cycle.self, Session.self, PerformedSet.self,
            Rating.self, Progression.self, PrescriptionChange.self, Note.self,
            CommandReceipt.self, GymSelection.self, InventoryRecord.self, RetiredGym.self,
        ]
    }
}
