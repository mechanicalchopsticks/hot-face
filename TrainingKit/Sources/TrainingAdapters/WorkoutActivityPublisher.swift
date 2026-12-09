import Foundation
import TrainingApplication

@MainActor
public protocol WorkoutActivityPublishing {
    associatedtype Card
    var activeCards: [Card] { get }
    func sessionID(of card: Card) -> UUID
    func end(_ card: Card) async
    func update(_ card: Card, state: WorkoutActivityState) async
    func request(_ id: UUID, state: WorkoutActivityState) throws
}

extension WorkoutActivityPublishing {
    /// Reconcile against the system registry, including cards restored after suspension.
    public func publish(_ workout: OpenWorkout?, start: UUID?, hide: UUID?) async throws -> UUID? {
        var current: Card?
        for card in activeCards {
            let id = sessionID(of: card)
            if id == workout?.id, id != hide, current == nil {
                current = card
            } else {
                await end(card)
            }
        }
        guard let workout else { return nil }
        let state = WorkoutActivityState(workout)
        if let current {
            await update(current, state: state)
        } else if start == workout.id {
            try request(workout.id, state: state)
        } else {
            return nil
        }
        return workout.id
    }
}
