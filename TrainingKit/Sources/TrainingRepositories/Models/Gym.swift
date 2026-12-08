import Foundation
import SwiftData
import TrainingDomain

extension TrainingSchemaV1 {
    @Model
    public final class Gym {
        @Attribute(.unique) public private(set) var id: UUID
        public var name: String
        private var equipmentData: Data
        var catalogData: Data?

        public init(id: UUID = UUID(), name: String, equipment: [EquipmentDescription] = []) throws {
            self.id = id
            self.name = name
            self.equipmentData = try JSONEncoder().encode(equipment)
        }

        public var equipment: [EquipmentDescription] {
            get throws { try JSONDecoder().decode([EquipmentDescription].self, from: equipmentData) }
        }

        public func replaceEquipment(_ equipment: [EquipmentDescription]) throws {
            equipmentData = try JSONEncoder().encode(equipment)
        }
    }
}
