import Foundation
import SwiftData

extension TrainingSchemaV1 {
    @Model
    final class GymSelection {
        @Attribute(.unique) private var key = "activeGym"
        var gymID: UUID

        init(gymID: UUID) {
            self.gymID = gymID
        }
    }
}
