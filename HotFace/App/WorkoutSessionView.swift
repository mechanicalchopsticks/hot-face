import SwiftUI
import TrainingAdapters
import TrainingApplication
import TrainingDomain
import TrainingInterface
import TrainingPresentation

struct WorkoutSessionView: View {
    @Environment(HealthWorkoutLifecycle.self) private var health
    @Environment(SessionActivityController.self) private var activity
    @State private var model: WorkoutSessionModel
    private var workout: OpenWorkout { model.workout }

    init(presentation: WorkoutPresentation, workout: OpenWorkout, declinedProgressionFor: Binding<UUID?>) {
        _model = State(initialValue: WorkoutSessionModel(presentation: presentation, workout: workout))
        _declinedProgressionFor = declinedProgressionFor
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @WeightProgressionPreference private var progressionMode
    @State private var discardID: UUID?
    @State private var confirmsFinish = false
    @State private var correcting: OpenWorkout.Rest?
    @State private var adjusting: ExercisePrescription?
    @Binding var declinedProgressionFor: UUID?

    var body: some View {
        if let summary = model.summary {
            FinishedWorkoutView(presentation: model.presentation, summary: summary) { dismiss() }
        } else {
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                training(at: timeline.date)
            }
        }
    }

    private func training(at date: Date) -> some View {
        let rest = workout.activeRest(at: date)
        let next = workout.nextSet
        let activeTimer = workout.timer.flatMap { [.preparation, .exercise].contains($0.phase(at: date)) ? $0 : nil }
        let startingID = rest == nil && workout.timer == nil && next?.number == 1 ? next?.exercise.id : nil
        return NavigationStack {
            ZStack {
                if let timer = activeTimer, let set = next {
                    WorkoutActiveHold(
                        exercise: set.exercise, setCount: set.count, equipment: set.equipment,
                        gymID: workout.prescription.gymID, timer: timer, date: date,
                        perform: { model.control($0, set: set, revision: timer.revision) }
                    ) {
                        supersetContent(rest: nil)
                        sessionNotices
                            .tint(.primary)
                    }
                } else if let rest, let set = next {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            WorkoutRestCards(
                                remaining: rest.endsAt.timeIntervalSince(date),
                                feedbackExercise: rest.feedbackTarget?.name,
                                completedSet: rest.completedSetNumber,
                                heading: transitionHeading,
                                adjust: { model.perform(.adjustRest(setID: rest.id, adjustment: $0)) },
                                answer: { model.perform(.answerRestFeedback(setID: rest.id, effort: $0)) },
                                correct: { correcting = rest }
                            ) {
                                setContent(set, rest: rest, at: date)
                            }
                            sessionNotices
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    }
                    .background(Color(uiColor: .systemGroupedBackground))
                } else if let set = next, workout.timer == nil {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            WorkoutReadyCards(
                                exercise: set.exercise, equipment: set.equipment, gymID: workout.prescription.gymID,
                                number: set.number, count: set.count,
                                nextSupersetMember: workout.rest == nil && workout.transition == .nextSupersetMember)
                            supersetContent(rest: nil)
                            if let progression = model.progression, progression.exerciseID == startingID {
                                VStack(alignment: .leading, spacing: 12) {
                                    Text("Progression suggestion").font(.headline)
                                    switch progression.advice {
                                    case .adjustManually:
                                        Text("Review this exercise manually at your current effort balance.")
                                        Button("Adjust exercise") { adjusting = set.exercise }
                                    case .suggested(let suggestion):
                                        ProgressionFields(suggestion: suggestion, loads: progression.loads) {
                                            load, repetitions in
                                            model.accept(
                                                suggestion, load: load, repetitions: repetitions,
                                                exerciseID: set.exercise.id, mode: progressionMode)
                                        }.id(progression.id)
                                    }
                                    Button("Continue with current values") {
                                        declinedProgressionFor = set.exercise.id
                                        model.clearProgression()
                                    }
                                }
                                .padding(18)
                                .background(
                                    Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
                            }
                            sessionNotices
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                    }
                    .background(Color(uiColor: .systemGroupedBackground))
                } else {
                    List {
                        sessionNotices
                        if let set = next {
                            Section { setContent(set, rest: nil, at: date) }
                        } else {
                            Label("All sets completed", systemImage: "checkmark.circle")
                        }
                    }
                }
            }
            .navigationTitle(Text(verbatim: workout.prescription.day.name))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                if workout.nextSet != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            if let next = workout.nextSet {
                                Button("Adjust exercise") { adjusting = next.exercise }
                                    .disabled(workout.timer != nil)
                            }
                            Button("Show on Lock Screen", systemImage: "lock.rectangle") {
                                model.republish()
                            }
                            if health.status == .running {
                                Label("Health session active", systemImage: "heart")
                            }
                            Button("Finish workout") { confirmsFinish = true }
                            Button("Discard workout", role: .destructive) { discardID = workout.id }
                        } label: {
                            Label("More", systemImage: "ellipsis.circle")
                        }
                    }
                }
            }
            .sheet(item: $adjusting) { exercise in
                WorkoutAdjustmentView(exercise: exercise, model: model) { action in
                    try model.apply(action)
                    if model.progression != nil { loadProgression(for: startingID) }
                }
            }
            .sheet(item: $correcting) { record in
                SetCorrectionView(record: record) { performance in
                    try model.apply(.correctSet(id: record.id, performance: performance))
                }
            }
            .safeAreaInset(edge: .bottom, spacing: activeTimer == nil ? nil : 0) {
                if activeTimer == nil || next == nil { primaryAction(rest: rest, at: date) }
            }
            .onReceive(NotificationCenter.default.publisher(for: .workoutControlPerformed)) { _ in model.refresh() }
            .onChange(of: scenePhase, initial: true) {
                if scenePhase == .active {
                    model.refresh(startActivity: true)
                }
            }
            .task(id: startingID) {
                if declinedProgressionFor != startingID { declinedProgressionFor = nil }
                loadProgression(for: startingID)
            }
            .task(id: workout.nextBoundary) {
                guard let end = workout.nextBoundary else { return }
                try? await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
                if !Task.isCancelled { model.refresh() }
            }
            .modifier(
                DiscardWorkoutConfirmation(sessionID: $discardID, discard: model.discard)
            )
            .onChange(of: model.shouldClose) { if model.shouldClose { dismiss() } }
            .confirmationDialog("Finish workout", isPresented: $confirmsFinish, titleVisibility: .visible) {
                Button("Finish workout", action: model.finish)
            } message: {
                Text("Your completed sets will be kept.")
            }
            .alert(
                model.failure == .finish ? LocalizedStringKey("Could not finish workout") : "Could not update workout",
                isPresented: Binding(get: { model.failure != nil }, set: { if !$0 { model.failure = nil } })
            ) {
                Button("OK") {}
            }
        }
    }

    private var transitionHeading: LocalizedStringKey? {
        switch workout.transition {
        case .nextSet: "Next set"
        case .nextExercise: "Next exercise"
        case .nextSupersetMember: "Next superset member"
        case nil: nil
        }
    }

    @ViewBuilder
    private var sessionNotices: some View {
        if activity.showingSession != workout.id {
            Button("Show on Lock Screen") { model.showActivity() }
            if activity.controlsUnavailable { Text("Lock Screen controls are unavailable.") }
        }
        switch health.status {
        case .denied: Text("Allow workouts in Health for reliable Lock Screen updates.")
        case .unavailable: Text("Health is unavailable. Lock Screen updates may be delayed.")
        default: EmptyView()
        }
        if activity.canRequestSounds {
            Button("Enable workout sounds on Lock Screen") { model.requestSounds() }
        }
        if activity.cuesUnavailable { Text("Lock Screen sounds are unavailable. Check notification settings.") }
    }

    @ViewBuilder
    private func setContent(_ set: OpenWorkout.PendingSet, rest: OpenWorkout.Rest?, at date: Date) -> some View {
        HStack {
            WorkoutSetHeader(name: set.exercise.name, number: set.number, count: set.count)
            if rest != nil, let action = workout.postponeAction {
                Spacer()
                Button("Postpone") { model.perform(action) }
                    .buttonStyle(.bordered)
            }
        }
        if rest != nil { Divider() }
        supersetContent(rest: rest)
        if let timer = workout.timer {
            if set.exercise.perSide { Text("Side \(timer.sideNumber) of 2") }
            if set.exercise.segments.count > 1 {
                Text("Hold \(timer.holdNumber) of \(set.exercise.segments.count)")
            }
            WorkoutPhaseView(workout: timer, at: date)
        }
        WorkoutSetPrescription(
            exercise: set.exercise, equipment: set.equipment, gymID: workout.prescription.gymID, showsIcons: rest != nil
        )
    }

    @ViewBuilder
    private func supersetContent(rest: OpenWorkout.Rest?) -> some View {
        if let round = workout.nextSupersetRound {
            Text("Superset · Round \(round.number) of \(round.count)")
            ForEach(workout.roundMembers) { member in
                HStack {
                    Text(verbatim: member.exercise.name)
                    Spacer()
                    switch member.status {
                    case .completed: Label("Completed", systemImage: "checkmark")
                    case .current:
                        if let rest {
                            let title: LocalizedStringKey =
                                rest.startsNextRound ? "Starts next round" : "Next exercise"
                            Label(title, systemImage: "arrow.right")
                        } else {
                            Label("Current", systemImage: "play.fill")
                        }
                    case .upcoming: Text("Upcoming")
                    case .skipped: Text("Skipped")
                    }
                }.fontWeight(member.status == .current ? .bold : .regular)
                    .accessibilityElement(children: .combine)
            }
        }
    }

    private func loadProgression(for exerciseID: UUID?) {
        model.loadProgression(for: exerciseID == declinedProgressionFor ? nil : exerciseID, mode: progressionMode)
    }

    private func primaryAction(rest: OpenWorkout.Rest?, at date: Date) -> some View {
        Group {
            if let rest {
                action("End rest") { model.perform(.adjustRest(setID: rest.id, adjustment: .end)) }
            } else if let set = workout.nextSet {
                if let timer = workout.timer {
                    VStack {
                        if timer.exerciseEnd == nil && timer.pausedSeconds == nil {
                            let sideStart = timer.sideNumber == 2 && timer.holdNumber == 1
                            action(sideStart ? "Start second side" : "Start next hold") {
                                model.control(.start, set: set, revision: timer.revision)
                            }.disabled(date < (timer.holdAvailableAt ?? .distantPast))
                        } else if timer.pausedSeconds == nil {
                            action("Pause") { model.control(.pause, set: set, revision: timer.revision) }
                        } else {
                            action("Resume") { model.control(.resume, set: set, revision: timer.revision) }
                        }
                        if let duration = set.exercise.timedHolds?.first,
                            timer.canCancel(firstHoldDuration: TimeInterval(duration), at: date)
                        {
                            Button("Cancel set") { model.control(.cancel, set: set, revision: timer.revision) }
                                .buttonStyle(.bordered)
                        }
                        Button {
                            model.control(.complete, set: set, revision: timer.revision)
                        } label: {
                            if set.exercise.perSide && timer.sideNumber == 1 {
                                Text("Finish side early")
                            } else {
                                Text("Finish set early")
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(timer.exerciseStart == nil && timer.pausedSeconds == nil && timer.holdNumber == 1)
                    }
                } else if set.timedDuration != nil {
                    action("Start set") {
                        model.control(.start, set: set, revision: workout.prescription.timerStartRevision ?? 0)
                    }
                } else {
                    action("Complete set") {
                        model.perform(.logCurrentSet(exerciseID: set.exercise.id, number: set.number))
                    }
                }
            } else {
                action("Finish workout", perform: model.finish)
            }
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .padding()
        .background(.bar)
    }

    private func action(_ title: LocalizedStringKey, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Text(title).frame(maxWidth: .infinity, minHeight: 32)
        }
    }

}

private struct ProgressionFields: View {
    @Environment(\.locale) private var locale
    let suggestion: WeightSuggestion
    let loads: [ExerciseLoad]
    let save: (ExerciseLoad, Int) -> Void
    @State private var selectedIndex: Int
    @State private var repetitions: Int

    init(suggestion: WeightSuggestion, loads: [ExerciseLoad], save: @escaping (ExerciseLoad, Int) -> Void) {
        self.suggestion = suggestion
        self.loads = loads
        self.save = save
        _selectedIndex = State(initialValue: loads.firstIndex(of: suggestion.load) ?? 0)
        _repetitions = State(initialValue: suggestion.repetitions)
    }

    var body: some View {
        Text(suggestion.reason.explanation)
        Picker("Load", selection: $selectedIndex) {
            ForEach(loads.indices, id: \.self) { index in
                Text(verbatim: TrainingDisplayFormat.load(loads[index], locale: locale)).tag(index)
            }
        }
        Text(suggestion.load.representation.title).font(.caption)
        Stepper("\(repetitions) reps", value: $repetitions, in: 1...Int.max)
        Button("Save as usual") {
            if loads.indices.contains(selectedIndex) { save(loads[selectedIndex], repetitions) }
        }
    }
}

struct WorkoutSetHeader: View {
    let name: String
    let number: Int
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: name).font(.title2.bold()).accessibilityIdentifier("workoutSetName")
            Text("Set \(number) of \(count)").font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

struct WorkoutRestCountdown: View {
    @Environment(\.locale) private var locale
    let remaining: TimeInterval
    var font: Font = .largeTitle.bold()

    var body: some View {
        let duration = Duration.seconds(max(0, ceil(remaining)))
        Text(verbatim: duration.formatted(.time(pattern: .minuteSecond).locale(locale)))
            .font(font.monospacedDigit())
            .accessibilityLabel(Text("Rest remaining"))
            .accessibilityValue(Text(verbatim: duration.formatted(.units().locale(locale))))
    }
}

struct WorkoutSetPrescription: View {
    @Environment(\.locale) private var locale
    let exercise: ExercisePrescription
    let equipment: EquipmentDescription?
    let gymID: UUID
    var showsIcons = false

    var body: some View {
        if showsIcons {
            rows.labelStyle(ExerciseEditorLabelStyle())
        } else {
            rows.labelStyle(.titleOnly)
        }
    }

    @ViewBuilder private var rows: some View {
        if let variant = exercise.variant {
            LabeledContent {
                Text(verbatim: variant)
            } label: {
                Label("Variant", systemImage: "slider.horizontal.3")
            }
        }
        LabeledContent {
            VStack(alignment: .trailing) {
                Text(
                    verbatim: exercise.segments.map { workoutSegmentLabel($0, locale: locale) }.joined(separator: " + ")
                )
                if exercise.perSide { Text("Per side").font(.caption) }
            }
            .multilineTextAlignment(.trailing)
        } label: {
            Label("Prescription", systemImage: exercise.timedHolds == nil ? "repeat" : "timer")
        }
        LabeledContent {
            if let load = exercise.load.value {
                VStack(alignment: .trailing) {
                    Text(verbatim: TrainingDisplayFormat.load(load, locale: locale))
                    Text(load.representation.title).font(.caption)
                    if case .estimated = exercise.load { Text("Estimated load").font(.caption) }
                }
            } else {
                Text("Undefined")
            }
        } label: {
            Label("Load", systemImage: "scalemass")
        }
        WorkoutEquipmentDetails(exercise: exercise, equipment: equipment, gymID: gymID)
    }

}

func workoutSegmentLabel(_ segment: ExerciseSegment, locale: Locale) -> String {
    switch segment {
    case .repetitions(let count): String(localized: "\(count) reps", locale: locale)
    case .seconds(let count): TrainingDisplayFormat.duration(seconds: count, locale: locale)
    case .toFailure: String(localized: TrainingDisplayFormat.toFailure(locale: locale))
    }
}

struct WorkoutEquipmentDetails: View {
    let exercise: ExercisePrescription
    let equipment: EquipmentDescription?
    let gymID: UUID

    var body: some View {
        LabeledContent {
            if let equipment {
                if equipment.isGeneric(in: gymID) {
                    Text(equipment.kind.title)
                } else {
                    Text(verbatim: equipment.name)
                }
            } else {
                Text("None")
            }
        } label: {
            Label("Equipment", systemImage: "dumbbell")
        }
        if let station = exercise.station ?? equipment?.station {
            LabeledContent {
                Text(verbatim: station)
            } label: {
                Label("Station", systemImage: "mappin")
            }
        }
        if let color = exercise.bandColor {
            LabeledContent {
                BandColorLabel(color: color)
            } label: {
                Label("Band color", systemImage: "swatchpalette")
            }
        }
        if let instructions = exercise.instructions {
            LabeledContent {
                Text(verbatim: instructions)
            } label: {
                Label("Instructions", systemImage: "text.alignleft")
            }
        }
    }
}

private struct SetCorrectionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    let record: OpenWorkout.Rest
    let save: (SetPerformance) throws -> Void
    @State private var values: [String] = []
    @State private var secondSide: [String] = []
    @State private var weight = ""
    @State private var failed = false

    var body: some View {
        NavigationStack {
            Form {
                if !secondSide.isEmpty { Text("First side") }
                ForEach(values.indices, id: \.self) { index in
                    let seconds = if case .seconds = record.prescribedSegments[index] { true } else { false }
                    if seconds {
                        durationCorrection($values[index])
                    } else {
                        TextField("Actual repetitions", text: $values[index]).keyboardType(.numberPad)
                    }
                }
                if !secondSide.isEmpty {
                    Text("Second side")
                    ForEach(secondSide.indices, id: \.self) { index in
                        durationCorrection($secondSide[index])
                    }
                }
                if record.prescribedSegments.contains(.toFailure) {
                    Text("Leave repetitions blank if you did not count them.")
                }
                if record.performance.perSide && secondSide.isEmpty { Text("Enter repetitions per side.") }
                if let load = record.performance.load {
                    LabeledContent(load.unit.rawValue) {
                        TextField("Actual load", text: $weight).keyboardType(.decimalPad)
                    }
                }
            }
            .navigationTitle("Correct set")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let corrected else { return }
                        do {
                            try save(corrected)
                            dismiss()
                        } catch { failed = true }
                    }.disabled(corrected == nil)
                }
            }
            .alert("Could not update workout", isPresented: $failed) { Button("OK") {} }
            .onAppear {
                values = record.performance.segments.map {
                    switch $0 {
                    case .toFailure: ""
                    case .seconds(let n), .repetitions(let n): String(n)
                    }
                }
                if record.performance.perSide,
                    record.prescribedSegments.allSatisfy({ if case .seconds = $0 { true } else { false } })
                {
                    secondSide =
                        record.performance.secondSideSegments?.compactMap {
                            if case .seconds(let seconds) = $0 { String(seconds) } else { nil }
                        } ?? values
                }
                if let load = record.performance.load {
                    weight = TrainingDisplayFormat.editableWeight(load.amount, locale: locale)
                }
            }
        }
    }

    private func durationCorrection(_ text: Binding<String>) -> some View {
        DurationPicker(
            "Duration", seconds: Binding(get: { Int(text.wrappedValue) ?? 0 }, set: { text.wrappedValue = String($0) }),
            range: 0...3600)
    }

    private var corrected: SetPerformance? {
        var result = record.performance
        guard values.count == record.prescribedSegments.count else { return nil }
        result.segments = []
        for (value, prescribed) in zip(values, record.prescribedSegments) {
            if value.isEmpty && prescribed == .toFailure {
                result.segments.append(.toFailure)
                continue
            }
            guard let n = Int(value) else { return nil }
            if case .seconds = prescribed {
                guard n >= 0 else { return nil }
                result.segments.append(.seconds(n))
            } else {
                guard n > 0 else { return nil }
                result.segments.append(.repetitions(n))
            }
        }
        if !secondSide.isEmpty {
            let seconds = secondSide.compactMap(Int.init)
            guard seconds.count == values.count, seconds.allSatisfy({ $0 >= 0 }) else { return nil }
            let segments = seconds.map(ExerciseSegment.seconds)
            result.secondSideSegments = segments == result.segments ? nil : segments
        }
        result.updateTimedCompletion(prescribed: record.prescribedSegments)
        if result.load != nil {
            guard let amount = TrainingDisplayFormat.parseWeight(weight, locale: locale) else { return nil }
            result.load?.amount = amount
        }
        return result
    }
}

struct RecordedLoadDetails: View {
    let load: ExerciseLoad
    @Environment(\.locale) private var locale

    var body: some View {
        Text(verbatim: TrainingDisplayFormat.load(load, locale: locale))
        Text(load.representation.title).font(.caption)
        if load.representation == .perImplement
            || (load.representation == .combined && load.implementCount > 1)
        {
            LabeledContent(
                "Dumbbells used",
                value: load.implementCount.formatted(.number.locale(locale)))
        }
    }
}
