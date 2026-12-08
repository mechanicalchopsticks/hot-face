import Foundation
import SwiftData

extension TrainingSchemaV1 {
    // Keep the original gym and its equipment addressable by archived routine IDs.
    @Model
    final class RetiredGym {
        @Attribute(.unique) var gymID: UUID

        init(gymID: UUID) { self.gymID = gymID }
    }
}
