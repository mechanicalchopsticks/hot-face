import Foundation
import SwiftData
import TrainingApplication
import TrainingDomain

public typealias WorkoutHistory = TrainingApplication.WorkoutHistory
public typealias ExerciseProgress = TrainingApplication.ExerciseProgress

extension CoordinatedModelStore: HistoryReading {
    public func historySnapshot() throws -> HistorySnapshot {
        try withContext { context in
            try HistorySnapshot(
                history: Self.workoutHistory(in: context), changes: Self.prescriptionChanges(in: context))
        }
    }

    public func workoutHistory() throws -> WorkoutHistory {
        try withContext { try Self.workoutHistory(in: $0) }
    }

    static func workoutHistory(in context: ModelContext) throws -> WorkoutHistory {
        let sessions = try context.fetch(
            FetchDescriptor<TrainingSchemaV1.Session>(
                predicate: #Predicate { $0.finishedAt != nil },
                sortBy: [SortDescriptor(\.finishedAt, order: .reverse), SortDescriptor(\.id)]))
        let sets = try Dictionary(
            grouping: context.fetch(
                FetchDescriptor<TrainingSchemaV1.PerformedSet>(
                    sortBy: [SortDescriptor(\.number)])), by: \.sessionID)
        let ratings = try Dictionary(
            grouping: context.fetch(FetchDescriptor<TrainingSchemaV1.Rating>()), by: \.sessionID)
        return try WorkoutHistory(
            sessions: sessions.map { session in
                try WorkoutSummary(
                    session: session, sets: sets[session.id, default: []], ratings: ratings[session.id, default: []])
            })
    }
}
