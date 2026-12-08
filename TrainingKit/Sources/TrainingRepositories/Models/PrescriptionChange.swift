import Foundation
import SwiftData
import TrainingDomain

extension TrainingSchemaV1 {
    @Model
    public final class PrescriptionChange {
        @Attribute(.unique) public private(set) var id: UUID
        public private(set) var routineID: UUID
        public private(set) var date: Date
        public private(set) var origin: String
        private var previousData: Data
        private var updatedData: Data

        public init(
            routineID: UUID, date: Date, origin: String,
            previous: ExercisePrescription?, updated: ExercisePrescription?
        ) throws {
            guard previous != nil || updated != nil else { throw CocoaError(.coderInvalidValue) }
            self.id = UUID()
            self.routineID = routineID
            self.date = date
            self.origin = origin
            self.previousData = try JSONEncoder().encode(previous)
            self.updatedData = try JSONEncoder().encode(updated)
        }

        public var previous: ExercisePrescription? {
            get throws { try JSONDecoder().decode(ExercisePrescription?.self, from: previousData) }
        }

        public var updated: ExercisePrescription? {
            get throws { try JSONDecoder().decode(ExercisePrescription?.self, from: updatedData) }
        }
    }
}
