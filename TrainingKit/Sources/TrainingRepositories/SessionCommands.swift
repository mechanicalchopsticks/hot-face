import Foundation
import SwiftData
import TrainingApplication
import TrainingDomain

private typealias V1 = TrainingSchemaV1
private typealias Receipt = TrainingSchemaV1.CommandReceipt

extension CoordinatedModelStore: SessionCommandApplying {
    /// The receipt and all effects share one save inside the app/extension write lock.
    public func apply(_ command: SessionCommand, clock: any WorkoutClock) throws -> SessionCommandResult {
        try withContext { context in
            let id = command.id
            let receipts = FetchDescriptor<Receipt>(predicate: #Predicate { $0.id == id })
            if let receipt = try context.fetch(receipts).first {
                guard try receipt.command == command else { throw SessionCommandError.conflictingIdentifier }
                return .alreadyApplied
            }

            let writer = SessionWriter(context: context, sessionID: command.sessionID)
            let date = clock.now
            if let session = try writer.session(), session.finishedAt == nil {
                try writer.reconcileTimer(in: session, at: date)
            }
            let reconciled = context.hasChanges
            let result: SessionCommandResult
            do {
                result = try writer.perform(command.action, at: date)
            } catch {
                // A rejected control must not undo an expiry or commit any of its own edits.
                if reconciled {
                    context.rollback()
                    if let session = try writer.session() {
                        try writer.reconcileTimer(in: session, at: date)
                        try saveSession(context)
                    }
                }
                throw error
            }
            context.insert(try Receipt(command))
            try saveSession(context)
            return result
        }
    }
}

struct SessionWriter {
    let context: ModelContext
    let sessionID: UUID

    func session() throws -> TrainingSchemaV1.Session? {
        let sessions = FetchDescriptor<V1.Session>(predicate: #Predicate { $0.id == sessionID })
        return try context.fetch(sessions).first
    }

    func workout(_ session: TrainingSchemaV1.Session, at date: Date) throws -> OpenWorkout {
        let sets = try context.fetch(
            FetchDescriptor<V1.PerformedSet>(
                predicate: #Predicate { $0.sessionID == sessionID },
                sortBy: [SortDescriptor(\.performedAt, order: .reverse)]))
        let prescription = try session.prescription
        let last = try sets.first.map { set in
            let id = set.exerciseID
            let ratings = FetchDescriptor<V1.Rating>(
                predicate: #Predicate { $0.sessionID == sessionID && $0.exerciseID == id })
            return OpenWorkout.LastSet(
                id: set.id, exerciseID: id, number: set.number, performedAt: set.performedAt,
                performance: Result { try set.performance }, exerciseRated: try context.fetchCount(ratings) > 0)
        }
        let numbers = Dictionary(grouping: sets, by: \.exerciseID).mapValues { Set($0.map(\.number)) }
        return try OpenWorkout(
            id: session.id, prescription: prescription,
            skipped: Set(session.skippedExerciseIDs), performedNumbers: numbers, last: last, at: date)
    }

    func perform(_ action: SessionCommand.Action, at date: Date) throws -> SessionCommandResult {
        let existing = try session()
        func openSession() throws -> V1.Session {
            guard let existing else { throw SessionCommandError.sessionNotFound }
            guard existing.finishedAt == nil else { throw SessionCommandError.sessionClosed }
            return existing
        }

        if try existing?.prescription.timer != nil {
            switch action {
            case .adjust, .editSuperset, .moveExercise, .reorderBlocks, .insertExercise, .skip, .skipAndAdvance,
                .completeSet, .logSet:
                throw SessionCommandError.invalidTimerTransition
            default: break
            }
        }
        switch action {
        case .start(let routineID, let gymID, let dayID, let cycleID):
            if let existing {
                let plan = try existing.prescription
                guard plan.routineID == routineID, plan.gymID == gymID, plan.day.id == dayID,
                    existing.cycleID == cycleID
                else { throw SessionCommandError.conflictingIdentifier }
                return .alreadyApplied
            }
            try start(routineID: routineID, gymID: gymID, dayID: dayID, cycleID: cycleID, at: date)
        case .logCurrentSet(let id, let number):
            let state = try workout(openSession(), at: date)
            guard state.timer == nil, state.activeRest(at: date) == nil, let set = state.nextSet,
                set.exercise.id == id, set.number == number, set.timedDuration == nil
            else { throw SessionCommandError.invalidSetNumber }
            return try perform(
                .logSet(exerciseID: id, number: number, performance: .init(asPrescribed: set.exercise)), at: date)
        case .logSet(let id, let number, let performance):
            _ = try perform(.completeSet(exerciseID: id, number: number, performance: performance), at: date)
            try finishIfResolved(openSession(), at: date)
        case .controlTimer(let id, let number, let revision, let action):
            let session = try openSession()
            let state = try workout(session, at: date)
            guard let set = state.nextSet, set.exercise.id == id, set.number == number,
                let holds = set.exercise.timedHolds,
                state.timer != nil || (action == .start && (state.rest?.endsAt ?? .distantPast) <= date)
            else { throw SessionCommandError.invalidTimerTransition }
            let timer =
                state.timer ?? WorkoutTimeline(setNumber: number, revision: state.prescription.timerStartRevision ?? 0)
            guard timer.holdNumber <= holds.count,
                action != .complete || timer.exerciseStart != nil || timer.pausedSeconds != nil || timer.holdNumber > 1,
                let next = timer.applying(
                    action, expectedRevision: revision, expectedSet: number,
                    exerciseDuration: TimeInterval(holds[timer.holdNumber - 1]), restDuration: 0,
                    clock: CommandClock(now: date))
            else { throw SessionCommandError.invalidTimerTransition }
            if action == .complete, let following = timer.followingSide(in: set.exercise, at: date) {
                var plan = state.prescription
                plan.timer = following
                try session.updatePrescription(plan)
            } else if action == .complete {
                try completeTimer(set: set, timer: timer, in: session, at: date)
            } else {
                var plan = state.prescription
                if action == .cancel {
                    plan.timer = nil
                    plan.timedExerciseID = nil
                    plan.timerStartRevision = next.revision
                } else {
                    plan.timer = next
                    plan.timedExerciseID = id
                }
                try session.updatePrescription(plan)
            }
        case .completeSet(let id, let number, let performance):
            return try recordSet(exerciseID: id, number: number, performance: performance, in: openSession(), at: date)
        case .moveExercise(let id, let toFront):
            let session = try openSession()
            var plan = try session.prescription
            guard let index = plan.day.exercises.firstIndex(where: { $0.id == id }) else {
                throw SessionCommandError.unknownExercise
            }
            let exercise = plan.day.exercises[index]
            if toFront || plan.restSelection?.blockID == exercise.executionBlockID {
                plan.restSelection = nil
            }
            var block = plan.day.exercises.filter {
                $0.id == id || (exercise.supersetID != nil && $0.supersetID == exercise.supersetID)
            }
            if toFront {
                block.removeAll { $0.id == id }
                block.insert(exercise, at: 0)
            }
            let ids = Set(block.map(\.id))
            plan.day.exercises.removeAll { ids.contains($0.id) }
            plan.day.exercises.insert(contentsOf: block, at: toFront ? 0 : plan.day.exercises.endIndex)
            try session.updatePrescription(plan)
        case .reorderBlocks(let original, let reordered, let moved):
            let session = try openSession()
            let current = try workout(session, at: date)
            var plan = current.prescription
            let blocks = SessionExerciseBlock.blocks(in: plan.day)
            let visible = Set(original)
            guard visible.count == original.count, reordered.count == original.count, Set(reordered) == visible,
                moved?.allSatisfy(visible.contains) != false,
                blocks.map(\.id).filter(visible.contains) == original
            else { throw SessionCommandError.unknownExercise }
            let byID = Dictionary(uniqueKeysWithValues: blocks.map { ($0.id, $0) })
            if let selection = plan.restSelection,
                let selected = blocks.first(where: { $0.exercises[0].executionBlockID == selection.blockID }),
                let index = original.firstIndex(of: selected.id), reordered[index] != selected.id,
                moved?.contains(selected.id) ?? true
            {
                plan.restSelection = nil
            }
            var replacement = reordered.compactMap { byID[$0] }.makeIterator()
            plan.day.exercises = blocks.flatMap { block in
                (visible.contains(block.id) ? replacement.next() ?? block : block).exercises
            }
            try updateOrder(
                plan, in: session, at: date,
                preservingRestUntil: current.activeRest(at: date) == nil ? current.rest?.endsAt ?? date : nil)
        case .editSuperset(let edit, let usual):
            try editSuperset(edit, saveAsUsual: usual, in: openSession(), at: date)
        case .insertExercise(let sourceID, let replacing, let usual):
            try insertExercise(sourceID, replacing: replacing, usual: usual, in: openSession(), at: date)
        case .adjust(let id, let sets, let segments, let load, let saveAsUsual):
            let session = try openSession()
            var snapshot = try session.prescription
            guard let index = snapshot.day.exercises.firstIndex(where: { $0.id == id }) else {
                throw SessionCommandError.unknownExercise
            }
            let performed = FetchDescriptor<V1.PerformedSet>(
                predicate: #Predicate { $0.sessionID == sessionID && $0.exerciseID == id })
            guard sets > 0, try context.fetch(performed).allSatisfy({ $0.number <= sets }) else {
                throw SessionCommandError.invalidSetNumber
            }
            let countChanged = sets != snapshot.day.exercises[index].sets
            func adjust(_ exercise: inout ExercisePrescription, count: Int?) {
                exercise.sets = count
                exercise.segments = segments
                exercise.load = load
            }
            // The correction form still describes the performed set when the next set changes during rest.
            if segments != snapshot.day.exercises[index].segments,
                let last = try context.fetch(performed).max(by: { $0.performedAt < $1.performedAt }),
                snapshot.restPrescription?.setID != last.id
            {
                snapshot.restPrescription = .init(setID: last.id, segments: snapshot.day.exercises[index].segments)
            }
            adjust(&snapshot.day.exercises[index], count: sets)
            try validateForEditing(RoutinePlan(name: snapshot.routineName, days: [snapshot.day]))
            var temporaryIDs = snapshot.temporaryExerciseIDs ?? []
            if saveAsUsual {
                guard let routine = try routineRecord(id: snapshot.routineID, context: context)
                else { throw SessionCommandError.missingRoutine }
                var plan = try routine.plan
                guard let d = plan.days.firstIndex(where: { $0.id == snapshot.day.id }),
                    let e = plan.days[d].exercises.firstIndex(where: { $0.id == id })
                else { throw SessionCommandError.unknownExercise }
                let previous = plan.days[d].exercises[e]
                adjust(&plan.days[d].exercises[e], count: countChanged ? sets : previous.sets)
                if previous != plan.days[d].exercises[e] {
                    try plan.days[d].validateSupersets(defaultSets: plan.defaultSets)
                    try routine.saveUsualPlan(plan, at: date, origin: "workout", in: context)
                }
                temporaryIDs.remove(id)
            } else {
                temporaryIDs.insert(id)
            }
            snapshot.temporaryExerciseIDs = temporaryIDs
            try session.updatePrescription(snapshot)
        case .postponeDuringRest(let setID, _, _):
            let session = try openSession()
            let state = try workout(session, at: date)
            guard state.postponeAction == action, let current = state.nextSet?.exercise,
                let rest = state.rest,
                let index = state.eligibleBlockIDs.firstIndex(of: current.executionBlockID)
            else { throw SessionCommandError.restUnavailable }
            var plan = state.prescription
            let next = state.eligibleBlockIDs[(index + 1) % state.eligibleBlockIDs.count]
            plan.restSelection = .init(setID: setID, blockID: next)
            plan.restOverride = .init(setID: setID, endsAt: rest.endsAt)
            try session.updatePrescription(plan)
        case .answerRestFeedback(let setID, let effort):
            let session = try openSession()
            let state = try workout(session, at: date)
            guard let rest = state.activeRest(at: date), rest.id == setID, let target = rest.feedbackTarget
            else { throw SessionCommandError.restUnavailable }
            if let effort {
                return try perform(.rate(exerciseID: target.id, effort: effort), at: date)
            }
            var plan = state.prescription
            plan.acknowledgedRestID = setID
            try session.updatePrescription(plan)
        case .adjustRest(let id, let adjustment):
            let session = try openSession()
            let workout = try workout(session, at: date)
            guard let rest = workout.activeRest(at: date), rest.id == id else {
                throw SessionCommandError.restUnavailable
            }
            var snapshot = workout.prescription
            snapshot.restOverride = .init(setID: id, endsAt: adjustment.applying(to: rest.endsAt, at: date))
            try session.updatePrescription(snapshot)
        case .correctSet(let id, let performance):
            _ = try openSession()
            let query = FetchDescriptor<V1.PerformedSet>(
                predicate: #Predicate { $0.sessionID == sessionID && $0.id == id })
            guard let set = try context.fetch(query).first else { throw SessionCommandError.invalidSetNumber }
            try set.correct(to: performance)
        case .rate(let id, let effort), .rateFinished(let id, let effort):
            guard let session = existing else { throw SessionCommandError.sessionNotFound }
            if case .rateFinished = action {
                guard session.finishedAt != nil else { throw SessionCommandError.sessionAlreadyOpen }
            } else {
                _ = try openSession()
            }
            _ = try session.exercise(id)
            let ratings = FetchDescriptor<V1.Rating>(
                predicate: #Predicate { $0.sessionID == sessionID && $0.exerciseID == id })
            if let rating = try context.fetch(ratings).first {
                guard rating.effort == effort else { throw SessionCommandError.conflictingRating }
                return .alreadyApplied
            }
            let sets = FetchDescriptor<V1.PerformedSet>(
                predicate: #Predicate { $0.sessionID == sessionID && $0.exerciseID == id })
            guard try context.fetchCount(sets) > 0 else { throw SessionCommandError.exerciseNotStarted }
            context.insert(V1.Rating(sessionID: sessionID, exerciseID: id, effort: effort, date: date))
            let query = FetchDescriptor<V1.Progression>(predicate: #Predicate { $0.exerciseID == id })
            let progression: V1.Progression
            if let stored = try context.fetch(query).first {
                progression = stored
            } else {
                progression = V1.Progression(exerciseID: id)
                context.insert(progression)
            }
            progression.balance = min(2, max(-2, progression.balance + (effort == .easy ? 1 : -1)))
        case .skip(let id), .skipAndAdvance(let id):
            let session = try openSession()
            _ = try session.exercise(id)
            guard !session.skippedExerciseIDs.contains(id) else { return .alreadyApplied }
            session.skippedExerciseIDs.append(id)
        case .restoreExercise(let id):
            let session = try openSession()
            _ = try session.exercise(id)
            guard session.skippedExerciseIDs.contains(id) else { return .alreadyApplied }
            var plan = try session.prescription
            if plan.timer != nil, plan.timedExerciseID == nil {
                // Older sessions inferred the timer's exercise from the pending order.
                plan.timedExerciseID = try workout(session, at: date).nextSet?.exercise.id
                try session.updatePrescription(plan)
            }
            session.skippedExerciseIDs.removeAll { $0 == id }
        case .discard:
            let session = try openSession()
            let sets = try context.fetch(
                FetchDescriptor<V1.PerformedSet>(predicate: #Predicate { $0.sessionID == sessionID }))
            for set in sets { context.delete(set) }
            // Ratings and their progression balances survive discard. Receipts protect retried commands.
            context.delete(session)
        case .finish:
            guard let session = existing else { throw SessionCommandError.sessionNotFound }
            guard session.finishedAt == nil else { return .alreadyApplied }
            var plan = try session.prescription
            if plan.timer != nil {
                plan.timer = nil
                plan.timedExerciseID = nil
                try session.updatePrescription(plan)
            }
            let sets = try context.fetch(
                FetchDescriptor<V1.PerformedSet>(predicate: #Predicate { $0.sessionID == sessionID }))
            let byExercise = Dictionary(grouping: sets, by: \.exerciseID)
            let partial = try plan.day.exercises.contains {
                (byExercise[$0.id]?.count ?? 0) < (try $0.snapshotSetCount)
            }
            if let cycleID = session.cycleID {
                let cycle = try cycle(with: cycleID)
                let dayID = plan.day.id
                if !cycle.completedDayIDs.contains(dayID) { cycle.completedDayIDs.append(dayID) }
            }
            session.finish(at: date, partial: partial)
        }
        return .applied
    }

    private func recordSet(
        exerciseID id: UUID, number: Int, performance: SetPerformance, in session: V1.Session, at date: Date
    ) throws -> SessionCommandResult {
        let target = try session.exercise(id)
        guard number > 0, number <= (try target.snapshotSetCount) else {
            throw SessionCommandError.invalidSetNumber
        }
        let sets = FetchDescriptor<V1.PerformedSet>(
            predicate: #Predicate {
                $0.sessionID == sessionID && $0.exerciseID == id && $0.number == number
            })
        if let set = try context.fetch(sets).first {
            guard try set.performance == performance else { throw SessionCommandError.conflictingSet }
            return .alreadyApplied
        }
        guard !session.skippedExerciseIDs.contains(id) else { throw SessionCommandError.skippedExercise }
        if target.supersetID != nil {
            let next = try workout(session, at: date).nextSet
            guard next?.exercise.id == id, next?.number == number else {
                throw SessionCommandError.invalidSetNumber
            }
        }
        context.insert(
            try V1.PerformedSet(
                sessionID: sessionID, exerciseID: id, number: number,
                performedAt: date, performance: performance))
        return .applied
    }

    private func finishIfResolved(_ session: V1.Session, at date: Date) throws {
        guard session.skippedExerciseIDs.isEmpty, try workout(session, at: date).nextSet == nil else { return }
        var plan = try session.prescription
        plan.summaryPending = true
        try session.updatePrescription(plan)
        _ = try perform(.finish, at: date)
    }

    private func editSuperset(_ edit: SupersetEdit, saveAsUsual: Bool, in session: V1.Session, at date: Date) throws {
        let current = try workout(session, at: date)
        var snapshot = current.prescription
        var priorSets = snapshot.setsBeforeSuperset ?? [:]
        switch edit {
        case .create(_, let members, let rounds, _):
            guard members.isSubset(of: current.pendingExercises.map(\.id)) else { throw SupersetError.invalidMembers }
            let sets = FetchDescriptor<V1.PerformedSet>(predicate: #Predicate { $0.sessionID == sessionID })
            for member in members { priorSets[member] = nil }
            for set in try context.fetch(sets) where members.contains(set.exerciseID) {
                guard set.number <= rounds else { throw SupersetError.incompatibleSetCounts }
                priorSets[set.exerciseID, default: []].insert(set.number)
            }
        case .dissolve(let id):
            for member in snapshot.day.exercises where member.supersetID == id { priorSets[member.id] = nil }
        }
        snapshot.setsBeforeSuperset = priorSets.isEmpty ? nil : priorSets
        try snapshot.day.apply(edit, defaultSets: 1)
        try validateForEditing(RoutinePlan(name: snapshot.routineName, days: [snapshot.day]))
        if saveAsUsual {
            guard let routine = try routineRecord(id: snapshot.routineID, context: context) else {
                throw SessionCommandError.missingRoutine
            }
            var plan = try routine.plan
            guard let index = plan.days.firstIndex(where: { $0.id == snapshot.day.id }) else {
                throw SessionCommandError.dayUnavailable
            }
            try plan.days[index].apply(edit, defaultSets: plan.defaultSets)
            try routine.saveUsualPlan(plan, at: date, origin: "workout", in: context)
        }
        try updateOrder(snapshot, in: session, at: date, preservingRestUntil: current.rest?.endsAt ?? date)
        try finishIfResolved(session, at: date)
    }

    private func updateOrder(
        _ prescription: SessionPrescription, in session: V1.Session, at date: Date, preservingRestUntil deadline: Date?
    ) throws {
        try session.updatePrescription(prescription)
        // A new successor can imply a longer rest, even when the previous successor was ready.
        if let deadline, let rest = try workout(session, at: date).rest {
            var plan = prescription
            plan.restOverride = .init(setID: rest.id, endsAt: deadline)
            try session.updatePrescription(plan)
        }
    }

    func reconcileTimer(in session: TrainingSchemaV1.Session, at date: Date) throws {
        var plan = try session.prescription
        guard var timer = plan.timer, let end = timer.exerciseEnd, end <= date else { return }
        guard let set = try workout(session, at: date).nextSet, set.number == timer.setNumber else {
            throw CocoaError(.coderReadCorrupt)
        }
        while let end = timer.exerciseEnd, end <= date, let next = timer.followingHold(in: set.exercise) {
            timer = next
        }
        if let end = timer.exerciseEnd, end <= date {
            try completeTimer(set: set, timer: timer, in: session, at: end)
        } else {
            plan.timer = timer
            try session.updatePrescription(plan)
        }
    }

    private func completeTimer(
        set: OpenWorkout.PendingSet, timer: WorkoutTimeline, in session: V1.Session, at date: Date
    ) throws {
        guard let performance = timer.performance(in: set.exercise, at: date) else {
            throw SessionCommandError.invalidTimerTransition
        }
        // The running timer pins this member even if an earlier member was restored.
        _ = try recordSet(
            exerciseID: set.exercise.id, number: set.number, performance: performance, in: session, at: date)
        var plan = try session.prescription
        plan.timer = nil
        plan.timedExerciseID = nil
        try session.updatePrescription(plan)
        try finishIfResolved(session, at: date)
    }

    private func insertExercise(_ sourceID: UUID, replacing: UUID?, usual: Bool, in session: V1.Session, at date: Date)
        throws
    {
        let current = try workout(session, at: date)
        var snapshot = current.prescription
        guard let routine = try routineRecord(id: snapshot.routineID, context: context)
        else { throw SessionCommandError.missingRoutine }
        var plan = try routine.plan
        guard let source = plan.days.flatMap(\.exercises).first(where: { $0.id == sourceID }),
            let d = plan.days.firstIndex(where: { $0.id == snapshot.day.id })
        else { throw SessionCommandError.unknownExercise }
        var newExercise = source.copiedForWorkout()
        newExercise.sets = plan.setCount(for: source)
        if let equipmentID = newExercise.equipmentID, !snapshot.equipment.contains(where: { $0.id == equipmentID }) {
            let gymID = snapshot.gymID
            let gyms = FetchDescriptor<V1.Gym>(predicate: #Predicate { $0.id == gymID })
            guard let gym = try context.fetch(gyms).first,
                let equipment = try (gym.equipment + EquipmentDescription.genericOptions(in: gymID)).first(where: {
                    $0.id == equipmentID
                })
            else { throw SessionCommandError.missingEquipment }
            snapshot.equipment.append(equipment)
        }
        if let replacing {
            guard let index = snapshot.day.exercises.firstIndex(where: { $0.id == replacing }) else {
                throw SessionCommandError.unknownExercise
            }
            let records = FetchDescriptor<V1.PerformedSet>(
                predicate: #Predicate { $0.sessionID == sessionID && $0.exerciseID == replacing })
            var previous = snapshot.day.exercises[index]
            snapshot.day.removeExercises(withIDs: [replacing])
            if try context.fetchCount(records) > 0 {
                previous.supersetID = nil
                snapshot.day.exercises.insert(previous, at: index)
                session.skippedExerciseIDs.append(replacing)
            }
            snapshot.day.exercises.insert(newExercise, at: index)
            if let selected = current.nextSet?.exercise, selected.executionBlockID == snapshot.restSelection?.blockID,
                let setID = current.lastPerformedSetID
            {
                // Removing a superset member can also turn the selected survivor into a standalone block.
                let successor =
                    selected.id == replacing ? newExercise : snapshot.day.exercises.first { $0.id == selected.id }
                if let successor, successor.executionBlockID != selected.executionBlockID {
                    snapshot.restSelection = .init(setID: setID, blockID: successor.executionBlockID)
                }
            }
        } else {
            snapshot.day.exercises.append(newExercise)
        }
        if usual {
            if let replacing {
                guard let index = plan.days[d].exercises.firstIndex(where: { $0.id == replacing }) else {
                    throw SessionCommandError.unknownExercise
                }
                var old = plan.days[d].exercises[index]
                old.sets = plan.setCount(for: old)
                plan.days[d].removeExercises(withIDs: [replacing])
                plan.days[d].exercises.insert(newExercise, at: index)
                context.insert(
                    try V1.PrescriptionChange(
                        routineID: routine.id, date: date, origin: "replacement", previous: old, updated: newExercise))
            } else {
                plan.days[d].exercises.append(newExercise)
            }
            plan.days[d].assignGroup(newExercise.group, to: newExercise.id)
            try routine.saveUsualPlan(plan, at: date, origin: "workout", in: context)
            context.insert(V1.Progression(exerciseID: newExercise.id))
        }
        try session.updatePrescription(snapshot)
    }

    private func start(routineID: UUID, gymID: UUID, dayID: UUID, cycleID: UUID?, at date: Date) throws {
        let open = FetchDescriptor<V1.Session>(predicate: #Predicate { $0.finishedAt == nil })
        guard try context.fetchCount(open) == 0 else { throw SessionCommandError.sessionAlreadyOpen }
        guard let routine = try activeRoutineRecord(in: gymID, context: context), routine.id == routineID else {
            throw SessionCommandError.missingRoutine
        }
        if let selected = try selectedGymID(in: context), selected != gymID { throw SessionCommandError.missingGym }
        let gyms = FetchDescriptor<V1.Gym>(predicate: #Predicate { $0.id == gymID })
        guard let gym = try context.fetch(gyms).first else { throw SessionCommandError.missingGym }
        let cycle = try cycleID.map(cycle(with:))
        if let cycle {
            guard cycle.orderedDayIDs.contains(dayID), !cycle.completedDayIDs.contains(dayID),
                !cycle.skippedDayIDs.contains(dayID)
            else { throw SessionCommandError.dayUnavailable }
        }
        let session = try V1.Session(
            id: sessionID, routine: routine, gym: gym, dayID: dayID, cycle: cycle, startedAt: date)
        let snapshot = try session.prescription
        try snapshot.day.validateSupersets(defaultSets: 1)
        let available = Set(snapshot.equipment.map(\.id))
        guard snapshot.day.exercises.compactMap(\.equipmentID).allSatisfy(available.contains) else {
            throw SessionCommandError.missingEquipment
        }
        context.insert(session)
    }

    private func cycle(with id: UUID) throws -> V1.Cycle {
        let cycles = FetchDescriptor<V1.Cycle>(predicate: #Predicate { $0.id == id })
        guard let cycle = try context.fetch(cycles).first else { throw SessionCommandError.missingCycle }
        return cycle
    }
}

private struct CommandClock: WorkoutClock {
    let now: Date
}

extension ExercisePrescription {
    fileprivate var snapshotSetCount: Int {
        get throws {
            guard let sets else { throw CocoaError(.coderReadCorrupt) }
            return sets
        }
    }
}

extension V1.Session {
    fileprivate func exercise(_ id: UUID) throws -> ExercisePrescription {
        guard let exercise = try prescription.day.exercises.first(where: { $0.id == id }) else {
            throw SessionCommandError.unknownExercise
        }
        return exercise
    }
}
