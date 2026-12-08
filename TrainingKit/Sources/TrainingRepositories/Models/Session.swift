import Foundation
import SwiftData
import TrainingDomain

extension TrainingSchemaV1 {
    @Model
    public final class Session {
        @Attribute(.unique) public private(set) var id: UUID
        public private(set) var startedAt: Date
        public private(set) var cycleID: UUID?
        public private(set) var finishedAt: Date?
        public private(set) var isPartial: Bool
        public var skippedExerciseIDs: [UUID]
        private var prescriptionData: Data

        public init(id: UUID = UUID(), routine: Routine, gym: Gym, dayID: UUID, cycle: Cycle? = nil, startedAt: Date)
            throws
        {
            guard routine.gymID == gym.id else { throw SessionCreationError.mismatchedGym }
            if let cycle, cycle.routineID != routine.id { throw SessionCreationError.mismatchedCycle }
            let plan = try routine.plan
            guard let day = plan.days.first(where: { $0.id == dayID }) else {
                throw SessionCreationError.missingDay
            }
            let prescription = try SessionPrescription(
                gymID: gym.id, gymName: gym.name, routineID: routine.id, routineRevision: routine.revision,
                plan: plan, day: day, equipment: gym.equipment + EquipmentDescription.genericOptions(in: gym.id)
            )
            self.prescriptionData = try JSONEncoder().encode(prescription)
            self.id = id
            self.startedAt = startedAt
            self.cycleID = cycle?.id
            self.isPartial = false
            self.skippedExerciseIDs = []
        }

        public var prescription: SessionPrescription {
            get throws { try JSONDecoder().decode(SessionPrescription.self, from: prescriptionData) }
        }

        func updatePrescription(_ value: SessionPrescription) throws {
            prescriptionData = try JSONEncoder().encode(value)
        }

        public func finish(at date: Date, partial: Bool) {
            finishedAt = date
            isPartial = partial
        }
    }
}

public enum SessionCreationError: Error {
    case mismatchedGym, mismatchedCycle, missingDay
}
