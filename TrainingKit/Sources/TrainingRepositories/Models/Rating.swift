import Foundation
import SwiftData
import TrainingDomain

extension TrainingSchemaV1 {
    @Model
    public final class Rating {
        @Attribute(.unique) public private(set) var id: UUID
        public private(set) var sessionID: UUID
        public private(set) var exerciseID: UUID
        public var effort: Effort
        public var date: Date

        public init(sessionID: UUID, exerciseID: UUID, effort: Effort, date: Date) {
            self.id = UUID()
            self.sessionID = sessionID
            self.exerciseID = exerciseID
            self.effort = effort
            self.date = date
        }
    }
}
