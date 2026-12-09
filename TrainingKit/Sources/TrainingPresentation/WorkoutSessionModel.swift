import Foundation
import Observation
import TrainingApplication
import TrainingDomain
import TrainingRepositories

@MainActor @Observable
public final class WorkoutSessionModel {
    public enum Failure { case update, finish }
    public let presentation: WorkoutPresentation
    public private(set) var workout: OpenWorkout
    public private(set) var summary: WorkoutSummary?
    public private(set) var shouldClose = false
    public var failure: Failure?
    public private(set) var progression: (id: UUID, exerciseID: UUID, advice: ProgressionAdvice, loads: [ExerciseLoad])?

    public init(presentation: WorkoutPresentation, workout: OpenWorkout) {
        self.presentation = presentation
        self.workout = workout
    }

    public func refresh(startActivity: Bool = false) {
        guard summary == nil, !shouldClose else { return }
        do {
            if let updated = try presentation.operations.load() {
                guard updated.id == workout.id, updated.reconciledAt >= workout.reconciledAt else { return }
                // Revisions restart for a different set. A cancellation retains the last revision.
                if let set = updated.nextSet, set.exercise.id == workout.nextSet?.exercise.id,
                    set.number == workout.nextSet?.number,
                    (updated.timer?.revision ?? updated.prescription.timerStartRevision ?? 0)
                        < (workout.timer?.revision ?? workout.prescription.timerStartRevision ?? 0)
                {
                    return
                }
                workout = updated
                shouldClose = updated.nextSet == nil && !updated.skippedExerciseIDs.isEmpty
                presentation.effect(.schedule(updated.countdownCues))
                presentation.effect(.refresh(start: startActivity && !shouldClose ? updated.id : nil))
                if startActivity && !shouldClose { presentation.effect(.beginHealth(updated.id)) }
            } else {
                presentation.effect(.schedule([]))
                presentation.effect(.refresh())
                do {
                    summary = try presentation.open().workoutSummary(id: workout.id)
                } catch SessionCommandError.sessionNotFound {
                    shouldClose = true
                }
            }
        } catch { failure = .update }
    }

    public func apply(_ action: SessionCommand.Action) throws {
        defer { refresh() }
        try presentation.operations.apply(.init(sessionID: workout.id, action: action))
    }

    public func perform(_ action: SessionCommand.Action) {
        do { try apply(action) } catch SessionCommandError.restUnavailable {} catch { failure = .update }
    }

    public func control(_ action: WorkoutAction, set: OpenWorkout.PendingSet, revision: Int) {
        perform(
            .controlTimer(exerciseID: set.exercise.id, number: set.number, expectedRevision: revision, action: action))
    }

    public func finish() {
        do { try apply(.finish) } catch { failure = .finish }
    }

    public func discard(_ id: UUID) throws {
        guard id == workout.id else { throw SessionCommandError.sessionNotFound }
        try presentation.discard(id)
        shouldClose = true
    }

    public func showActivity() { presentation.effect(.showActivity(workout.id)) }
    public func republish() { presentation.effect(.republish(workout.id)) }
    public func requestSounds() { presentation.effect(.requestSounds) }

    public func clearProgression() { progression = nil }

    public func loadProgression(for exerciseID: UUID?, mode: WeightProgressionMode) {
        do {
            guard let exerciseID,
                let offer = try presentation.open().progressionOffer(
                    routineID: workout.prescription.routineID, exerciseID: exerciseID, sessionID: workout.id,
                    clock: presentation.clock, mode: mode)
            else {
                progression = nil
                return
            }
            if let progression, progression.exerciseID == exerciseID, progression.advice == offer.advice,
                progression.loads == offer.loads
            {
                return
            }
            progression = (UUID(), exerciseID, offer.advice, offer.loads)
        } catch {
            progression = nil
            failure = .update
        }
    }

    public func accept(
        _ suggestion: WeightSuggestion, load: ExerciseLoad, repetitions: Int, exerciseID: UUID,
        mode: WeightProgressionMode
    ) {
        do {
            try presentation.open().acceptProgressionSuggestion(
                suggestion, load: load, repetitions: repetitions,
                routineID: workout.prescription.routineID, exerciseID: exerciseID, sessionID: workout.id,
                clock: presentation.clock, mode: mode)
            progression = nil
            refresh()
        } catch {
            refresh()
            loadProgression(for: exerciseID, mode: mode)
            failure = .update
        }
    }

    public func adjustment(for exerciseID: UUID) throws -> (
        gym: GymProfile?, canSaveAsUsual: Bool, previous: ExercisePrescription?
    ) {
        let store = try presentation.open()
        let prescription = workout.prescription
        let gym = try store.gymCatalog().gyms.first { $0.id == prescription.gymID }
        let routine = try store.routine(id: prescription.routineID)
        let usual =
            routine?.plan.days.first { $0.id == prescription.day.id }?.exercises.contains { $0.id == exerciseID }
            == true
        return (gym, usual, try store.previousAdjustment(for: exerciseID, in: prescription.routineID))
    }
}
