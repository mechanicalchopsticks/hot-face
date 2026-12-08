import Foundation
import SwiftData
import TrainingDomain

extension TrainingSchemaV1 {
    @Model
    public final class PerformedSet {
        @Attribute(.unique) public private(set) var id: UUID
        public private(set) var sessionID: UUID
        public private(set) var exerciseID: UUID
        public private(set) var number: Int
        public private(set) var performedAt: Date
        private var performanceData: Data

        public init(
            sessionID: UUID, exerciseID: UUID, number: Int, performedAt: Date,
            performance: SetPerformance
        ) throws {
            self.id = UUID()
            self.sessionID = sessionID
            self.exerciseID = exerciseID
            self.number = number
            self.performedAt = performedAt
            self.performanceData = try JSONEncoder().encode(performance)
        }

        public var performance: SetPerformance {
            get throws { try JSONDecoder().decode(SetPerformance.self, from: performanceData) }
        }

        public func correct(to performance: SetPerformance) throws {
            performanceData = try JSONEncoder().encode(performance)
        }
    }
}
