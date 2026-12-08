import Foundation
import SwiftData
import TrainingDomain

extension TrainingSchemaV1 {
    @Model
    public final class Routine {
        @Attribute(.unique) public private(set) var id: UUID
        public private(set) var gymID: UUID
        public private(set) var revision: Int
        public var isArchived: Bool
        private var planData: Data

        public init(id: UUID = UUID(), gymID: UUID, plan: RoutinePlan) throws {
            self.id = id
            self.gymID = gymID
            self.revision = 1
            self.isArchived = false
            self.planData = try JSONEncoder().encode(plan)
        }

        public var plan: RoutinePlan {
            get throws { try JSONDecoder().decode(RoutinePlan.self, from: planData) }
        }

        public func replacePlan(_ newPlan: RoutinePlan) throws {
            guard try plan != newPlan else { return }
            planData = try JSONEncoder().encode(newPlan)
            revision += 1
        }
    }
}
