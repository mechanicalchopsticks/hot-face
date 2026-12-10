import Foundation
import TrainingDomain

public struct PrescriptionHistoryEntry: Identifiable, Sendable {
    public enum Equipment: Equatable, Sendable {
        case generic(EquipmentDescription.Kind)
        case named(String)
        case unavailable(UUID)
    }

    public let previousEquipment: Equipment?
    public let updatedEquipment: Equipment?
    public let id: UUID
    public let routineID: UUID
    public let date: Date
    public let origin: String
    public let previous: ExercisePrescription?
    public let updated: ExercisePrescription?

    package init(
        previousEquipment: Equipment?, updatedEquipment: Equipment?, id: UUID, routineID: UUID, date: Date,
        origin: String, previous: ExercisePrescription?, updated: ExercisePrescription?
    ) {
        self.previousEquipment = previousEquipment
        self.updatedEquipment = updatedEquipment
        self.id = id
        self.routineID = routineID
        self.date = date
        self.origin = origin
        self.previous = previous
        self.updated = updated
    }
}
