import Foundation
import SwiftData
import TrainingDomain

extension ExercisePrescription {
    var executionBlockID: UUID { supersetID ?? id }
}

public struct WorkoutTimingCue: Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case holdStarted, lastHoldStarted, holdEnded, sideCompleted, setCompleted, lastSetCompleted, restCompleted
    }

    public let date: Date
    public let kind: Kind
    public let secondsBeforeEnd: Int

    init(date: Date, kind: Kind, secondsBeforeEnd: Int = 0) {
        self.date = date
        self.kind = kind
        self.secondsBeforeEnd = secondsBeforeEnd
    }

    public var showsNotification: Bool {
        secondsBeforeEnd == 0 && kind != .holdStarted && kind != .lastHoldStarted
    }
}

/// Keeps an undelivered boundary cue when reconciliation publishes the next hold or set.
public struct ForegroundWorkoutCues {
    private var pending: [WorkoutTimingCue] = []

    public init() {}

    public var nextDate: Date? { pending.first?.date }

    public mutating func update(_ cues: [WorkoutTimingCue], at date: Date) {
        pending = pending.filter { $0.date <= date } + cues.filter { $0.date > date }
    }

    public mutating func takeDue(at date: Date) -> WorkoutTimingCue? {
        // A suspended foreground task must not replay an expired countdown in a burst.
        pending.removeAll { date.timeIntervalSince($0.date) >= 1 }
        guard let first = pending.first, first.date <= date else { return nil }
        return pending.removeFirst()
    }
}

public struct OpenWorkout: Identifiable, Sendable {
    public struct PendingSet: Sendable {
        public let exercise: ExercisePrescription
        public let equipment: EquipmentDescription?
        public let number: Int
        public let count: Int

        /// Prescribed work for the entire set, excluding preparation and breaks.
        public var timedDuration: TimeInterval? {
            guard let holds = exercise.timedHolds else { return nil }
            let perSideDuration = holds.reduce(0.0) { $0 + TimeInterval($1) }
            return exercise.perSide ? 2 * perSideDuration : perSideDuration
        }
    }

    public enum Transition: Sendable {
        case nextSet, nextExercise, nextSupersetMember
    }

    public struct Rest: Identifiable, Sendable {
        public let id: UUID
        public let exercise: ExercisePrescription
        public let feedbackTarget: ExercisePrescription?
        public let performance: SetPerformance
        public let prescribedSegments: [ExerciseSegment]
        public let completedSetNumber: Int
        public let endsAt: Date
        public let betweenExercises: Bool
        public let startsNextRound: Bool
    }

    public let id: UUID
    public let reconciledAt: Date
    public let prescription: SessionPrescription
    public struct RoundMember: Identifiable, Sendable {
        public enum Status: Sendable { case completed, current, upcoming, skipped }
        public let exercise: ExercisePrescription
        public let status: Status
        public var id: UUID { exercise.id }
    }

    private let performedNumbers: [UUID: Set<Int>]
    public func completedSetCount(for exerciseID: UUID) -> Int {
        performedNumbers[exerciseID]?.count ?? 0
    }

    public var roundMembers: [RoundMember] {
        guard let current = nextSet, let group = current.exercise.supersetID, let round = nextSupersetRound else {
            return []
        }
        return prescription.day.exercises.filter { $0.supersetID == group }.map { exercise in
            let completedSets = performedNumbers[exercise.id, default: []]
            let status: RoundMember.Status
            if exercise.id == current.exercise.id {
                status = .current
            } else if completedSets.contains(where: {
                prescription.roundNumber(for: exercise, set: $0) == round.number
            }) {
                status = .completed
            } else if skippedExerciseIDs.contains(exercise.id) {
                status = .skipped
            } else {
                status = completedSets.count == exercise.sets ? .completed : .upcoming
            }
            return RoundMember(exercise: exercise, status: status)
        }
    }

    public let skippedExerciseIDs: Set<UUID>
    public let pendingExercises: [ExercisePrescription]
    let lastPerformedSetID: UUID?
    let eligibleBlockIDs: [UUID]
    public var postponeAction: SessionCommand.Action? {
        guard let rest = activeRest(at: reconciledAt), rest.betweenExercises,
            eligibleBlockIDs.count > 1, let nextSet
        else { return nil }
        return .postponeDuringRest(
            setID: rest.id, exerciseID: nextSet.exercise.id, revision: prescription.restSelection?.revision)
    }

    public let transition: Transition?
    public let nextSet: PendingSet?
    /// The pending set after the current one completes, including superset round order.
    public let followingSet: PendingSet?
    public let rest: Rest?
    public var timer: WorkoutTimeline? { prescription.timer }
    public var nextSupersetRound: (number: Int, count: Int)? {
        guard let set = nextSet, let id = set.exercise.supersetID else { return nil }
        return (prescription.roundNumber(for: set.exercise, set: set.number), prescription.roundCount(in: id))
    }

    public func activeRest(at date: Date) -> Rest? {
        guard timer == nil, let rest, date < rest.endsAt else { return nil }
        return rest
    }

    public var nextBoundary: Date? {
        activeRest(at: reconciledAt)?.endsAt ?? timer?.nextBoundary(after: reconciledAt)
    }

    /// Pending cues stop at the next transition that requires user input.
    public var timingCues: [WorkoutTimingCue] {
        guard let set = nextSet, var hold = timer, let durations = set.exercise.timedHolds else {
            return rest.map { [.init(date: $0.endsAt, kind: .restCompleted)] } ?? []
        }
        var cues: [WorkoutTimingCue] = []
        while let start = hold.exerciseStart, let end = hold.exerciseEnd {
            let lastHold = hold.holdNumber == durations.count
            if cues.last?.date != start {
                cues.append(.init(date: start, kind: lastHold && durations.count > 1 ? .lastHoldStarted : .holdStarted))
            }
            let kind: WorkoutTimingCue.Kind
            if !lastHold {
                kind = .holdEnded
            } else if set.exercise.perSide && hold.sideNumber == 1 {
                kind = .sideCompleted
            } else {
                kind = set.number == set.count ? .lastSetCompleted : .setCompleted
            }
            let next = hold.followingHold(in: set.exercise)
            cues.append(.init(date: end, kind: kind))
            guard let next else {
                if let duration = restAfterCurrentSet, duration > 0 {
                    cues.append(.init(date: end.addingTimeInterval(duration), kind: .restCompleted))
                }
                break
            }
            hold = next
        }
        return cues
    }

    /// Expand phase boundaries into audible beats. A shared boundary belongs to the phase that ended.
    public var countdownCues: [WorkoutTimingCue] {
        if timer == nil && activeRest(at: reconciledAt) == nil { return [] }
        var beats: [WorkoutTimingCue] = []
        var previousBoundary: Date?
        for boundary in timingCues {
            defer { previousBoundary = boundary.date }
            let isStart = boundary.kind == .holdStarted || boundary.kind == .lastHoldStarted
            if isStart && (timer?.exerciseStart != boundary.date || timer?.holdAvailableAt == boundary.date) {
                continue
            }
            for seconds in [2, 1, 0] {
                let date = boundary.date.addingTimeInterval(-Double(seconds))
                guard date >= reconciledAt, previousBoundary.map({ date > $0 }) ?? true else { continue }
                beats.append(.init(date: date, kind: boundary.kind, secondsBeforeEnd: seconds))
            }
        }
        return beats
    }

    public var restAfterCurrentSet: TimeInterval? {
        guard let set = nextSet, let followingSet else { return nil }
        return prescription.restDuration(
            after: set.exercise, completedSet: set.number, before: followingSet.exercise, nextSet: followingSet.number)
    }

    init(
        session: TrainingSchemaV1.Session, performed: [TrainingSchemaV1.PerformedSet], lastExerciseRated: Bool,
        at date: Date
    ) throws {
        reconciledAt = date
        id = session.id
        let prescription = try session.prescription
        self.prescription = prescription

        let byExercise = Dictionary(grouping: performed, by: \.exerciseID)
        performedNumbers = byExercise.mapValues { Set($0.map(\.number)) }
        let skipped = Set(session.skippedExerciseIDs)
        skippedExerciseIDs = skipped
        let lastExercise = prescription.day.exercises.first { $0.id == performed.first?.exerciseID }
        lastPerformedSetID = performed.first?.id
        // Keep the choice through expiry and all sets of the chosen block, including its superset rounds.
        let selection = prescription.restSelection
        let preferredBlock: UUID? =
            selection?.setID == lastPerformedSetID || selection?.blockID == lastExercise?.executionBlockID
            ? selection?.blockID : nil
        var candidates: [(set: PendingSet, block: Int, round: Int, index: Int)] = []
        var remaining: [ExercisePrescription] = []
        var blockIndices: [UUID: Int] = [:]
        var eligibleBlockPositions: [UUID: Int] = [:]
        for (index, exercise) in prescription.day.exercises.enumerated() {
            let blockID = exercise.executionBlockID
            let firstIndex = blockIndices[blockID] ?? index
            blockIndices[blockID] = firstIndex
            guard !skipped.contains(exercise.id) else { continue }
            guard let count = exercise.sets, count > 0 else { throw CocoaError(.coderReadCorrupt) }
            let completed = performedNumbers[exercise.id, default: []]
            let numbers = (1...count).lazy.filter { !completed.contains($0) }.prefix(2)
            guard !numbers.isEmpty else { continue }
            eligibleBlockPositions[blockID] = firstIndex
            // A choice promotes only this block. The session day remains the baseline for subsequent taps.
            let block = preferredBlock == blockID ? -1 : firstIndex
            remaining.append(exercise)
            let equipment = prescription.equipment.first { $0.id == exercise.equipmentID }
            for number in numbers {
                let set = PendingSet(exercise: exercise, equipment: equipment, number: number, count: count)
                candidates.append((set, block, prescription.roundNumber(for: exercise, set: number), index))
            }
        }
        candidates.sort {
            ($0.block, $0.round, $0.index, $0.set.number) < ($1.block, $1.round, $1.index, $1.set.number)
        }
        if let timer = prescription.timer, let id = prescription.timedExerciseID,
            let index = candidates.firstIndex(where: { $0.set.exercise.id == id && $0.set.number == timer.setNumber }),
            index != 0
        {
            let active = candidates.remove(at: index)
            candidates.insert(active, at: 0)
        }
        eligibleBlockIDs = eligibleBlockPositions.sorted { $0.value < $1.value }.map(\.key)
        pendingExercises = remaining
        let pending = candidates.first?.set
        nextSet = pending
        followingSet = candidates.dropFirst().first?.set

        // The set's saved timestamp is the start of rest, including when a completion is retried.
        if let pending, let last = performed.first,
            let exercise = lastExercise
        {
            let sameSuperset = exercise.supersetID != nil && exercise.supersetID == pending.exercise.supersetID
            if exercise.id == pending.exercise.id {
                transition = .nextSet
            } else {
                transition = sameSuperset ? .nextSupersetMember : .nextExercise
            }
            let completedRound = prescription.roundNumber(for: exercise, set: last.number)
            let startsNextRound =
                sameSuperset && completedRound > 0
                && prescription.roundNumber(for: pending.exercise, set: pending.number) > completedRound
            let seconds = prescription.restDuration(
                after: exercise, completedSet: last.number, before: pending.exercise, nextSet: pending.number)
            let override = prescription.restOverride
            let deadline = override?.setID == last.id ? override?.endsAt : nil
            let performance = try last.performance
            let original = prescription.restPrescription
            let segments = original?.setID == last.id ? original?.segments : exercise.segments
            let prescribedSegments = segments?.count == performance.segments.count ? segments : nil
            let browsing = prescription.restSelection?.setID == last.id
            let betweenExercises = browsing || (!sameSuperset && pending.exercise.id != last.exerciseID)
            let wantsFeedback =
                betweenExercises && performedNumbers[exercise.id]?.count == exercise.sets
                && !lastExerciseRated && prescription.acknowledgedRestID != last.id
            rest =
                seconds > 0 || browsing
                ? Rest(
                    id: last.id, exercise: exercise, feedbackTarget: wantsFeedback ? exercise : nil,
                    performance: performance,
                    prescribedSegments: prescribedSegments ?? performance.segments, completedSetNumber: last.number,
                    endsAt: deadline ?? last.performedAt.addingTimeInterval(seconds),
                    betweenExercises: betweenExercises,
                    startsNextRound: startsNextRound)
                : nil
        } else {
            transition = nil
            rest = nil
        }
    }
}

extension CoordinatedModelStore {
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
            guard session.finishedAt == nil else { return nil }
            return try writer.workout(session, at: date)
        }
    }
}
