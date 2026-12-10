import Foundation
import TrainingDomain

public struct WorkoutSummary: Identifiable, Sendable {
    public struct RecordedSet: Identifiable, Sendable {
        public let id: UUID
        let sessionID: UUID
        let exerciseID: UUID
        public let performedAt: Date
        public let number: Int
        public let performance: SetPerformance

        package init(
            id: UUID, sessionID: UUID, exerciseID: UUID, performedAt: Date, number: Int, performance: SetPerformance
        ) {
            self.id = id
            self.sessionID = sessionID
            self.exerciseID = exerciseID
            self.performedAt = performedAt
            self.number = number
            self.performance = performance
        }
    }

    public struct Exercise: Identifiable, Sendable {
        public var id: UUID { prescription.id }
        public let prescription: ExercisePrescription
        public let sets: [RecordedSet]
        public let effort: Effort?
        public let skipped: Bool
        public var unperformed: Int { max(0, (prescription.sets ?? 0) - sets.count) }

        package init(prescription: ExercisePrescription, sets: [RecordedSet], effort: Effort?, skipped: Bool) {
            self.prescription = prescription
            self.sets = sets
            self.effort = effort
            self.skipped = skipped
        }
    }

    public let id: UUID
    public let snapshot: SessionPrescription
    public let startedAt: Date
    public var duration: TimeInterval { finishedAt.timeIntervalSince(startedAt) }
    public var name: String { snapshot.day.name }
    public let finishedAt: Date
    public let partial: Bool
    public let exercises: [Exercise]

    package init(
        id: UUID, snapshot: SessionPrescription, startedAt: Date, finishedAt: Date, partial: Bool, exercises: [Exercise]
    ) {
        self.id = id
        self.snapshot = snapshot
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.partial = partial
        self.exercises = exercises
    }
}
