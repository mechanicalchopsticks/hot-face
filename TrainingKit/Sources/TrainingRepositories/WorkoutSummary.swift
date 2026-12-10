import Foundation
import SwiftData
import TrainingApplication
import TrainingDomain

public typealias WorkoutSummary = TrainingApplication.WorkoutSummary

extension WorkoutSummary {
    init(session: TrainingSchemaV1.Session, context: ModelContext) throws {
        let sessionID = session.id
        let sets = try context.fetch(
            FetchDescriptor<TrainingSchemaV1.PerformedSet>(
                predicate: #Predicate { $0.sessionID == sessionID }, sortBy: [SortDescriptor(\.number)]))
        let ratings = try context.fetch(
            FetchDescriptor<TrainingSchemaV1.Rating>(
                predicate: #Predicate { $0.sessionID == sessionID }))
        try self.init(session: session, sets: sets, ratings: ratings)
    }

    init(session: TrainingSchemaV1.Session, sets: [TrainingSchemaV1.PerformedSet], ratings: [TrainingSchemaV1.Rating])
        throws
    {
        guard let finished = session.finishedAt else { throw SessionCommandError.sessionNotFound }
        let snapshot = try session.prescription
        let grouped = Dictionary(grouping: sets, by: \.exerciseID)
        let exercises = try snapshot.day.exercises.map { exercise in
            try Exercise(
                prescription: exercise,
                sets: grouped[exercise.id, default: []].map {
                    RecordedSet(
                        id: $0.id, sessionID: session.id, exerciseID: exercise.id, performedAt: $0.performedAt,
                        number: $0.number, performance: try $0.performance)
                }, effort: ratings.first { $0.exerciseID == exercise.id }?.effort,
                skipped: session.skippedExerciseIDs.contains(exercise.id))
        }
        self.init(
            id: session.id, snapshot: snapshot, startedAt: session.startedAt, finishedAt: finished,
            partial: session.isPartial, exercises: exercises)
    }
}

extension CoordinatedModelStore {
    public func pendingWorkoutSummary() throws -> WorkoutSummary? {
        try withContext { context in
            var query = FetchDescriptor<TrainingSchemaV1.Session>(
                predicate: #Predicate { $0.finishedAt != nil }, sortBy: [SortDescriptor(\.finishedAt, order: .reverse)])
            query.fetchLimit = 1
            guard let session = try context.fetch(query).first, try session.prescription.summaryPending == true else {
                return nil
            }
            return try WorkoutSummary(session: session, context: context)
        }
    }

    public func acknowledgeWorkoutSummary(id: UUID) throws {
        try withContext { context in
            let writer = SessionWriter(context: context, sessionID: id)
            guard let session = try writer.session() else { throw SessionCommandError.sessionNotFound }
            var plan = try session.prescription
            guard plan.summaryPending == true else { return }
            plan.summaryPending = nil
            try session.updatePrescription(plan)
            try context.save()
        }
    }

    public func workoutSummary(id: UUID) throws -> WorkoutSummary {
        try withContext { context in
            let query = FetchDescriptor<TrainingSchemaV1.Session>(predicate: #Predicate { $0.id == id })
            guard let session = try context.fetch(query).first else { throw SessionCommandError.sessionNotFound }
            return try WorkoutSummary(session: session, context: context)
        }
    }
}
