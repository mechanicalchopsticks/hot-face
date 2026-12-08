import Foundation
import SwiftData

extension TrainingSchemaV1 {
    @Model
    public final class Progression {
        @Attribute(.unique) public private(set) var exerciseID: UUID
        public var balance: Int
        public var returnRepetitions: Int?

        public init(exerciseID: UUID) {
            self.exerciseID = exerciseID
            self.balance = 0
        }
    }
}
