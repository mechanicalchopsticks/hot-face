import Foundation
import SwiftData
import TrainingApplication
import TrainingDomain

public typealias HistoricalLoad = TrainingApplication.HistoricalLoad
public typealias GymLoadHistory = TrainingApplication.GymLoadHistory

extension CoordinatedModelStore {
    public func loadHistory(in gymID: UUID) throws -> GymLoadHistory {
        try withContext { context in
            var history = GymLoadHistory()
            for session in try context.fetch(FetchDescriptor<TrainingSchemaV1.Session>()) {
                let snapshot = try session.prescription
                guard snapshot.gymID == gymID else { continue }
                let id = session.id
                let sets = FetchDescriptor<TrainingSchemaV1.PerformedSet>(
                    predicate: #Predicate { $0.sessionID == id },
                    sortBy: [SortDescriptor(\.performedAt, order: .reverse), SortDescriptor(\.number, order: .reverse)])
                for set in try context.fetch(sets) {
                    guard let exercise = snapshot.day.exercises.first(where: { $0.id == set.exerciseID }) else {
                        continue
                    }
                    let key = GymLoadHistory.key(exercise.name)
                    if let newer = history.latest[key], newer.performedAt >= set.performedAt { continue }
                    guard let load = try set.performance.load else { continue }
                    let station =
                        exercise.station ?? snapshot.equipment.first { $0.id == exercise.equipmentID }?.station
                    history.latest[key] = HistoricalLoad(
                        load: load, performedAt: set.performedAt, exercise: exercise, station: station)
                }
            }
            return history
        }
    }
}
