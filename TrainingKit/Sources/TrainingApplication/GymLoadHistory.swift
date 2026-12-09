import Foundation
import TrainingDomain

public struct HistoricalLoad: Sendable {
    public let load: ExerciseLoad
    public let performedAt: Date
    public let exercise: ExercisePrescription
    public let station: String?

    package init(load: ExerciseLoad, performedAt: Date, exercise: ExercisePrescription, station: String?) {
        self.load = load
        self.performedAt = performedAt
        self.exercise = exercise
        self.station = station
    }

    public func confirmed(amount: Decimal) -> PrescribedLoad {
        var edited = load
        edited.amount = amount
        return .confirmed(edited)
    }
}

public struct GymLoadHistory: Sendable {
    package init() {}
    package var latest: [String: HistoricalLoad] = [:]

    public subscript(exerciseName: String) -> HistoricalLoad? {
        latest[Self.key(exerciseName)]
    }

    public func suggestion(for exercise: ExercisePrescription) -> HistoricalLoad? {
        exercise.load == .undefined ? self[exercise.name] : nil
    }

    package static func key(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
