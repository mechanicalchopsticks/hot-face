import Foundation
import SwiftData

extension TrainingSchemaV1 {
    @Model
    public final class Note {
        @Attribute(.unique) public private(set) var id: UUID
        public private(set) var date: Date
        public var exerciseID: UUID?
        public var sessionID: UUID?
        public var text: String

        public init(id: UUID = UUID(), date: Date, text: String, exerciseID: UUID? = nil, sessionID: UUID? = nil) {
            self.id = id
            self.date = date
            self.text = text
            self.exerciseID = exerciseID
            self.sessionID = sessionID
        }
    }
}
