import Foundation
import Observation
import TrainingApplication
import TrainingDomain
import TrainingRepositories

@MainActor @Observable
public final class TrainingFeatureModel {
    public enum StartError { case missingEquipment, invalidSelection }
    public let presentation: WorkoutPresentation
    public private(set) var active: ManualRoutine?
    public private(set) var cycle: RoutineCycle?
    public private(set) var openWorkout: OpenWorkout?
    public private(set) var loadFailed = false
    public var summary: WorkoutSummary?
    public var declinedProgressionFor: UUID?
    public var startError: StartError?
    public var updateFailed = false
    public var finishFailed = false
    private var presentedID: UUID?

    public init(presentation: WorkoutPresentation) {
        self.presentation = presentation
    }

    public func reload(scheduleAudio: Bool = true) {
        do {
            let workout = try presentation.operations.load()
            if openWorkout?.id != workout?.id || declinedProgressionFor != workout?.nextSet?.exercise.id {
                declinedProgressionFor = nil
            }
            openWorkout = workout
            if scheduleAudio { presentation.effect(.schedule(workout?.countdownCues ?? [])) }
            active = nil
            cycle = nil
            if workout == nil && presentedID == nil && summary == nil {
                let store = try presentation.open()
                summary = try store.pendingWorkoutSummary()
                if summary == nil {
                    let routines = RoutineOperations(clock: presentation.clock) { store }
                    let selection = try routines.activeCycle()
                    cycle = selection?.cycle
                    active = selection?.routine
                }
            }
            loadFailed = false
        } catch { loadFailed = true }
    }

    public func start(day: RoutineDay) {
        startError = nil
        guard let active, let cycle, cycle.availableDayIDs.contains(day.id) else {
            startError = .invalidSelection
            return
        }
        do {
            let sessionID = UUID()
            if try presentation.operations.start(
                sessionID: sessionID, routineID: active.id, gymID: active.gymID, dayID: day.id, cycleID: cycle.id)
                == .applied
            {
                presentation.effect(.refresh(start: sessionID))
            }
            reload()
        } catch SessionCommandError.missingEquipment {
            startError = .missingEquipment
        } catch {
            reload()
            startError = .invalidSelection
        }
    }

    public func resume() -> OpenWorkout? {
        reload()
        guard !loadFailed, let workout = openWorkout, workout.nextSet != nil else { return nil }
        presentedID = workout.id
        return workout
    }

    public func close() {
        if let presentedID { presentation.effect(.hide(presentedID)) }
        presentedID = nil
        reload()
    }

    public func apply(_ action: SessionCommand.Action, to id: UUID) throws {
        defer { reload() }
        try presentation.operations.apply(.init(sessionID: id, action: action)) {
            presentation.effect(.refresh())
        }
    }

    public func update(_ action: SessionCommand.Action, in id: UUID) {
        do { try apply(action, to: id) } catch { updateFailed = true }
    }

    public func discard(_ id: UUID) throws {
        defer { reload() }
        try presentation.discard(id)
    }

    public func finish() {
        guard let openWorkout else { return }
        defer { reload() }
        do {
            try presentation.operations.apply(.init(sessionID: openWorkout.id, action: .finish)) {
                presentation.effect(.schedule([]))
                presentation.effect(.refresh())
            }
            summary = try presentation.open().workoutSummary(id: openWorkout.id)
        } catch { finishFailed = true }
    }
}
