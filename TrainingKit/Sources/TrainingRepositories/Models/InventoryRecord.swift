import Foundation
import SwiftData
import TrainingDomain

extension TrainingSchemaV1 {
    @Model
    final class InventoryRecord {
        @Attribute(.unique) var gymID: UUID
        var data: Data

        init(gymID: UUID, inventory: GymInventory) throws {
            self.gymID = gymID
            data = try JSONEncoder().encode(inventory)
        }

        var inventory: GymInventory {
            get throws { try JSONDecoder().decode(GymInventory.self, from: data) }
        }
    }
}
