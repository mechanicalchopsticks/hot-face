import Foundation
import SwiftData
import TrainingApplication
import TrainingDomain

extension CoordinatedModelStore: OpenWorkoutReading {
    public func previousAdjustment(for exerciseID: UUID, in routineID: UUID) throws -> ExercisePrescription? {
        try withContext { context in
            let sessions = FetchDescriptor<TrainingSchemaV1.Session>(
                predicate: #Predicate { $0.finishedAt != nil }, sortBy: [SortDescriptor(\.finishedAt, order: .reverse)])
            for session in try context.fetch(sessions) {
                let plan = try session.prescription
                if plan.routineID == routineID, plan.temporaryExerciseIDs?.contains(exerciseID) == true,
                    let exercise = plan.day.exercises.first(where: { $0.id == exerciseID })
                {
                    return exercise
                }
            }
            return nil
        }
    }

    public func openWorkout(clock: (any WorkoutClock)? = nil) throws -> OpenWorkout? {
        try withContext { context in
            var sessions = FetchDescriptor<TrainingSchemaV1.Session>(predicate: #Predicate { $0.finishedAt == nil })
            sessions.fetchLimit = 1
            guard let session = try context.fetch(sessions).first else { return nil }
            let writer = SessionWriter(context: context, sessionID: session.id)
            let date = clock?.now ?? .now
            try writer.reconcileTimer(in: session, at: date)
            if context.hasChanges { try context.save() }
            guard session.finishedAt == nil else { return nil }
            return try writer.workout(session, at: date)
        }
    }
}
