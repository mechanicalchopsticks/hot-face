import Foundation
import SwiftData

extension TrainingSchemaV1 {
    @Model
    public final class Cycle {
        @Attribute(.unique) public private(set) var id: UUID
        public private(set) var routineID: UUID
        public var orderedDayIDs: [UUID]
        public var completedDayIDs: [UUID]
        public var skippedDayIDs: [UUID]

        public init(routineID: UUID, orderedDayIDs: [UUID]) {
            self.id = UUID()
            self.routineID = routineID
            self.orderedDayIDs = orderedDayIDs
            self.completedDayIDs = []
            self.skippedDayIDs = []
        }
    }
}
