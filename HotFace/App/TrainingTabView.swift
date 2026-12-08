import SwiftUI
import TrainingAdapters
import TrainingApplication
import TrainingDomain
import TrainingInterface
import TrainingRepositories

struct TrainingTabView: View {
    let dependencies: TrainingDependencies
    private enum Destination { case train, routines, history, settings }
    @State private var selectedTab = Destination.train
    @State private var newRoutineGymID: UUID?

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Train", systemImage: "figure.strengthtraining.traditional", value: .train) {
                ActiveRoutineView(
                    loadWorkout: dependencies.openWorkout, openStore: dependencies.openStore, clock: dependencies.clock)
            }
            Tab("Routines", systemImage: "list.bullet.clipboard", value: .routines) {
                RoutinesView(newRoutineGymID: $newRoutineGymID)
            }
            Tab("History", systemImage: "clock", value: .history) {
                HistoryView()
            }
            Tab("Settings", systemImage: "gearshape", value: .settings) {
                GymSettingsView(operations: dependencies.gymCatalog, openStore: dependencies.openStore) { gymID in
                    newRoutineGymID = gymID
                    selectedTab = .routines
                }
            }
        }
    }
}

private struct ActiveRoutineView: View {
    let loadWorkout: OpenWorkoutQuery
    let openStore: () throws -> CoordinatedModelStore
    let clock: any WorkoutClock

    @EnvironmentObject private var audio: HoldAudioDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var active: ManualRoutine?
    @State private var cycle: RoutineCycle?
    @State private var openWorkout: OpenWorkout?
    @State private var presentedWorkout: OpenWorkout?
    @State private var workoutEdit: WorkoutEdit?
    @State private var previewExercise: ExercisePrescription?
    @State private var declinedProgressionFor: UUID?
    @State private var updateFailed = false
    @State private var discardID: UUID?
    @State private var confirmsFinish = false
    @State private var summary: WorkoutSummary?
    @State private var finishFailed = false
    @State private var loadFailed = false
    @State private var startError: LocalizedStringKey?

    var body: some View {
        NavigationStack {
            Group {
                if loadFailed {
                    ContentUnavailableView {
                        Label("Could not load routines", systemImage: "exclamationmark.triangle")
                    } actions: {
                        Button("Try again", action: reload)
                    }
                } else if let openWorkout {
                    let boundary = presentedWorkout == nil ? openWorkout.nextBoundary : nil
                    List {
                        SessionExerciseRows(workout: openWorkout, preview: { previewExercise = $0 }) { action in
                            do { try apply(action, to: openWorkout.id) } catch { updateFailed = true }
                        }
                    }
                    .id(openWorkout.id)
                    .sheet(item: $previewExercise) { selected in
                        if let exercise = openWorkout.prescription.day.exercises.first(where: { $0.id == selected.id })
                        {
                            ExercisePeekSheet(workout: openWorkout, exercise: exercise) { action in
                                previewExercise = nil
                                do { try apply(action, to: openWorkout.id) } catch { updateFailed = true }
                            }
                            .presentationDetents([.medium, .large])
                            .presentationDragIndicator(.visible)
                        }
                    }
                    .listStyle(.insetGrouped)
                    .listSectionSpacing(12)
                    .contentMargins(.top, 6, for: .scrollContent)
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        Button {
                            presentedWorkout = openWorkout
                        } label: {
                            Label("Continue workout", systemImage: "play.fill")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 31)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(openWorkout.nextSet == nil)
                        .tint(workoutListBlue)
                        .controlSize(.large)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.bar)
                    }
                    .toolbar {
                        if openWorkout.timer == nil {
                            ToolbarItem(placement: .topBarLeading) { EditButton() }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            workoutMenu(openWorkout)
                        }
                    }
                    .task(id: boundary) {
                        guard let boundary else { return }
                        do { try await Task.sleep(for: .seconds(max(0, boundary.timeIntervalSinceNow))) } catch {
                            return
                        }
                        reload()
                    }
                } else if let active, let cycle {
                    CycleDayList(routine: active, cycle: cycle) { day in
                        start(day: day, routine: active, cycle: cycle)
                    }
                } else {
                    EmptySectionContent(
                        heading: "No active routine", systemImage: "figure.strengthtraining.traditional",
                        message: "Your training days will appear here when a routine is active.")
                }
            }
            .navigationDestination(item: $workoutEdit) { edit in
                if let openWorkout {
                    WorkoutEditDestination(edit: edit, workout: openWorkout) { action in
                        try apply(action, to: openWorkout.id)
                    }
                    .id(openWorkout.id)
                }
            }
            .navigationTitle("Train")
            .navigationBarTitleDisplayMode(.inline)
            .modifier(DiscardWorkoutConfirmation(sessionID: $discardID, didDiscard: reload))
            .confirmationDialog("Finish workout", isPresented: $confirmsFinish, titleVisibility: .visible) {
                Button("Finish workout") { finishOpenWorkout() }
            } message: {
                Text("Your completed sets will be kept.")
            }
            .sheet(item: $summary, onDismiss: reload) { value in
                FinishedWorkoutView(summary: value) { summary = nil }
            }
            .alert("Could not update workout", isPresented: $updateFailed) { Button("OK") {} }
            .alert("Could not finish workout", isPresented: $finishFailed) { Button("OK") {} }
            .sheet(item: $presentedWorkout, onDismiss: closeWorkoutScreen) { workout in
                WorkoutSessionView(workout: workout, declinedProgressionFor: $declinedProgressionFor)
            }
            .alert(
                "Could not start workout",
                isPresented: Binding(get: { startError != nil }, set: { if !$0 { startError = nil } }),
                presenting: startError
            ) { _ in
                Button("OK") {}
            } message: { message in
                Text(message)
            }
        }
        .onAppear(perform: reload)
        .onChange(of: scenePhase) { if scenePhase == .active { reload() } }
        .onReceive(NotificationCenter.default.publisher(for: .workoutControlPerformed)) { _ in reload() }
    }

    private func workoutMenu(_ workout: OpenWorkout) -> some View {
        Menu {
            if workout.timer == nil {
                Button("Add exercise", systemImage: "plus") { workoutEdit = .add }
                if let set = workout.nextSet {
                    Button("Replace exercise", systemImage: "arrow.triangle.2.circlepath") {
                        workoutEdit = .replace(set.exercise.id)
                    }
                }
                if workout.pendingExercises.count >= 2
                    || workout.pendingExercises.contains(where: { $0.supersetID != nil })
                {
                    Button("Supersets", systemImage: "link") { workoutEdit = .supersets }
                }
                Divider()
            }
            Button("Finish workout", systemImage: "flag.checkered") { confirmsFinish = true }
            Button("Discard workout", systemImage: "trash", role: .destructive) { discardID = workout.id }
        } label: {
            Label("More", systemImage: "ellipsis")
        }
    }

    private func closeWorkoutScreen() {
        HealthWorkoutController.shared.end()
        if let id = openWorkout?.id { SessionActivityController.shared.refresh(hideFor: id) }
        reload()
    }

    private func apply(_ action: SessionCommand.Action, to sessionID: UUID) throws {
        defer { reload() }
        _ = try openStore().apply(
            SessionCommand(sessionID: sessionID, action: action), clock: clock)
        SessionActivityController.shared.refresh()
    }

    private func finishOpenWorkout() {
        guard let openWorkout else { return }
        do {
            let store = try openStore()
            _ = try store.apply(SessionCommand(sessionID: openWorkout.id, action: .finish), clock: clock)
            audio.schedule([])
            SessionActivityController.shared.refresh()
            summary = try store.workoutSummary(id: openWorkout.id)
            reload()
        } catch { finishFailed = true }
    }

    private func reload() {
        do {
            let workout = try loadWorkout()
            if openWorkout?.id != workout?.id || declinedProgressionFor != workout?.nextSet?.exercise.id {
                declinedProgressionFor = nil
            }
            openWorkout = workout
            if scenePhase == .active { audio.schedule(workout?.countdownCues ?? []) }
            let needsRoutine = workout == nil && presentedWorkout == nil
            if needsRoutine && summary == nil {
                let store = try openStore()
                summary = try store.pendingWorkoutSummary()
                let routine = try summary == nil ? store.activeRoutine() : nil
                cycle = try routine.map { try store.currentCycle(for: $0.id) }
                active = routine
            } else {
                cycle = nil
                active = nil
            }
            loadFailed = false
        } catch { loadFailed = true }
    }

    private func start(day: RoutineDay, routine: ManualRoutine, cycle: RoutineCycle) {
        do {
            let store = try openStore()
            let sessionID = UUID()
            _ = try store.apply(
                SessionCommand(
                    sessionID: sessionID,
                    action: .start(routineID: routine.id, gymID: routine.gymID, dayID: day.id, cycleID: cycle.id)),
                clock: clock)
            SessionActivityController.shared.refresh(startFor: sessionID)
            reload()
        } catch SessionCommandError.missingEquipment {
            startError = "Assigned equipment was deleted. Choose a replacement."
        } catch {
            reload()
            startError = "Check your routine and try again."
        }
    }
}

private struct EmptySectionContent: View {
    let heading: LocalizedStringKey
    let systemImage: String
    let message: LocalizedStringKey

    var body: some View {
        GeometryReader { viewport in
            ScrollView {
                ContentUnavailableView {
                    Label(heading, systemImage: systemImage)
                } description: {
                    Text(message)
                }
                .frame(maxWidth: .infinity, minHeight: viewport.size.height)
            }
            .defaultScrollAnchor(.top, for: .initialOffset)
        }
    }
}

private enum WorkoutEdit: Hashable {
    case add
    case replace(UUID)
    case supersets

    var title: LocalizedStringKey {
        switch self {
        case .add: "Add exercise"
        case .replace: "Replace exercise"
        case .supersets: "Supersets"
        }
    }
}

private struct WorkoutEditDestination: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    let edit: WorkoutEdit
    let workout: OpenWorkout
    let apply: (SessionCommand.Action) throws -> Void
    @State private var plan: RoutinePlan?
    @State private var usual = false
    @State private var failed = false

    var body: some View {
        Group {
            if let plan {
                switch edit {
                case .add: catalog(plan, replacing: nil)
                case .replace(let id): catalog(plan, replacing: id)
                case .supersets:
                    SupersetEditor(
                        day: workout.prescription.day, available: workout.pendingExercises,
                        defaultSets: plan.defaultSets, roundRest: workout.prescription.restBetweenSets,
                        finalRest: workout.prescription.restBetweenExercises, isWorkout: true,
                        usualDay: plan.days.first { $0.id == workout.prescription.day.id }
                    ) { edit, usual in
                        try apply(.editSuperset(edit, saveAsUsual: usual))
                        dismiss()
                    }
                }
            } else {
                ProgressView()
            }
        }
        .navigationTitle(edit.title)
        .task {
            do {
                plan = try TrainingStorage.openStore().routine(id: workout.prescription.routineID)?.plan
                failed = plan == nil
            } catch { failed = true }
        }
        .alert("Could not update workout", isPresented: $failed) {
            Button("OK") { if plan == nil { dismiss() } }
        }
    }

    private func catalog(_ plan: RoutinePlan, replacing: UUID?) -> some View {
        List {
            Toggle("Save as usual", isOn: $usual)
            let day = RoutineDay(name: "", exercises: plan.days.flatMap(\.exercises))
            ForEach(ExerciseGroupSection.sections(for: day)) { group in
                Section {
                    ForEach(group.exercises) { exercise in
                        Button {
                            do {
                                try apply(
                                    .insertExercise(sourceID: exercise.id, replacing: replacing, saveAsUsual: usual))
                                dismiss()
                            } catch { failed = true }
                        } label: {
                            Text(verbatim: exercise.name)
                        }
                    }
                } header: {
                    if let heading = group.heading(locale: locale) { Text(verbatim: heading) }
                }
            }
        }
    }
}

private let workoutListBlue = Color(red: 0.16, green: 0.30, blue: 0.75)
private let workoutListGreen = Color(red: 0.12, green: 0.44, blue: 0.31)

private struct TrainingProgressMarks: View {
    let completed: Int
    let total: Int

    var body: some View {
        Group {
            if total <= 8 {
                HStack(spacing: 3) {
                    ForEach(0..<total, id: \.self) { index in
                        Capsule().fill(index < completed ? workoutListGreen : Color.secondary.opacity(0.22))
                            .frame(width: 11, height: 4)
                    }
                }
            } else {
                ProgressView(value: Double(completed), total: Double(total)).tint(workoutListGreen).frame(width: 64)
            }
        }.accessibilityHidden(true)
    }
}

private struct CycleDayList: View {
    let routine: ManualRoutine
    let cycle: RoutineCycle
    let start: (RoutineDay) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let byID = Dictionary(uniqueKeysWithValues: routine.plan.days.map { ($0.id, $0) })
        let skipped = Set(cycle.skippedDayIDs)
        let days = cycle.orderedDayIDs.filter { !skipped.contains($0) }.compactMap { byID[$0] }
        let completed = Set(cycle.completedDayIDs).intersection(days.map(\.id))
        let next = cycle.availableDayIDs.first
        return List {
            Section {
                ForEach(days) { day in
                    let done = completed.contains(day.id)
                    let upcoming = day.id == next
                    let label = HStack(spacing: 12) {
                        Group {
                            if done {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(colorScheme == .dark ? Color.green : workoutListGreen)
                            } else if upcoming {
                                Image(systemName: "play.circle.fill")
                                    .foregroundStyle(colorScheme == .dark ? Color.cyan : workoutListBlue)
                            } else {
                                Image(systemName: "circle").foregroundStyle(.secondary.opacity(0.48))
                            }
                        }.font(.system(size: 20)).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: day.name).font(.body.weight(upcoming ? .bold : .medium))
                                .foregroundStyle(done ? .secondary : .primary)
                            Group {
                                if day.exercises.count == 1 {
                                    Text("1 exercise")
                                } else {
                                    Text("\(day.exercises.count) exercises")
                                }
                            }.font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if !done {
                            Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary).accessibilityHidden(true)
                        }
                    }.frame(minHeight: 44).contentShape(Rectangle())
                    Group {
                        if done {
                            label.accessibilityElement(children: .combine)
                                .accessibilityValue("Completed")
                                .accessibilityIdentifier("completedCycleDay")
                        } else {
                            Button {
                                start(day)
                            } label: {
                                label
                            }
                            .buttonStyle(.plain)
                            .accessibilityValue(upcoming ? Text("Next") : Text(verbatim: ""))
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                }
            } header: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: routine.plan.name).font(.largeTitle.bold()).foregroundStyle(Color(uiColor: .label))
                        .accessibilityAddTraits(.isHeader)
                    HStack(spacing: 8) {
                        TrainingProgressMarks(completed: completed.count, total: days.count)
                        if days.count == 1 {
                            Text("\(completed.count) of 1 day completed")
                        } else {
                            Text("\(completed.count) of \(days.count) days completed")
                        }
                    }.font(.subheadline).foregroundStyle(Color(uiColor: .secondaryLabel))
                }.textCase(nil)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 12, trailing: 0))
            }
        }.listStyle(.insetGrouped).contentMargins(.top, 6, for: .scrollContent)
    }
}

private enum ExerciseRowAction: Hashable {
    case select, postpone, skip, restore

    static func available(for id: UUID, pending: Bool, workout: OpenWorkout) -> [Self] {
        if workout.skippedExerciseIDs.contains(id) { return [.restore] }
        return pending && workout.timer == nil ? [.select, .postpone, .skip] : []
    }

    func command(for id: UUID) -> SessionCommand.Action {
        switch self {
        case .select: .moveExercise(id: id, toFront: true)
        case .postpone: .moveExercise(id: id, toFront: false)
        case .skip: .skipAndAdvance(exerciseID: id)
        case .restore: .restoreExercise(exerciseID: id)
        }
    }

    @ViewBuilder var label: some View {
        switch self {
        case .select: Label("Select exercise", systemImage: "arrow.up.to.line")
        case .postpone: Label("Postpone exercise", systemImage: "clock.arrow.circlepath")
        case .skip: Label("Skip exercise", systemImage: "forward.end.fill")
        case .restore: Label("Restore exercise", systemImage: "arrow.uturn.backward")
        }
    }

    var tint: Color {
        switch self {
        case .skip: .red
        case .postpone: .orange
        case .select, .restore: workoutListBlue
        }
    }
}

private struct ExercisePeekSheet: View {
    @Environment(\.dismiss) private var dismiss
    let workout: OpenWorkout
    let exercise: ExercisePrescription
    let apply: (SessionCommand.Action) -> Void

    var body: some View {
        let pending = workout.pendingExercises.contains { $0.id == exercise.id }
        let actions = ExerciseRowAction.available(for: exercise.id, pending: pending, workout: workout)
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: exercise.name).font(.title2.bold()).accessibilityIdentifier("exercisePeekName")
                        let completed = workout.completedSetCount(for: exercise.id)
                        Text("Sets completed: \(completed) of \(exercise.sets ?? 1)")
                            .font(.subheadline).foregroundStyle(.secondary)
                        if workout.skippedExerciseIDs.contains(exercise.id) {
                            Text("Skipped")
                        } else if !pending {
                            Text("Completed")
                        }
                    }
                    WorkoutSetPrescription(
                        exercise: exercise,
                        equipment: workout.prescription.equipment.first { $0.id == exercise.equipmentID },
                        gymID: workout.prescription.gymID, showsIcons: true)
                }
                if !actions.isEmpty {
                    Section {
                        ForEach(actions, id: \.self) { action in
                            Button {
                                apply(action.command(for: exercise.id))
                            } label: {
                                action.label
                            }
                        }
                    }
                }
            }
            .navigationTitle("Exercise details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }
}

private struct SessionExerciseRows: View {
    @Environment(\.editMode) private var editMode
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var hidesCompleted = false
    let workout: OpenWorkout
    let preview: (ExercisePrescription) -> Void
    let apply: (SessionCommand.Action) -> Void

    var body: some View {
        let pending = Set(workout.pendingExercises.map(\.id))
        let day = workout.prescription.day
        let completed = Set(day.exercises.map(\.id)).subtracting(pending).subtracting(workout.skippedExerciseIDs)
        let blocks = SessionExerciseBlock.blocks(in: day)
        let allSections = ExerciseGroupSection.sections(
            for: RoutineDay(name: "", exercises: blocks.map { $0.exercises[0] }))
        let wholeSupersetAnchors = Set(
            allSections.compactMap { section in
                section.exercises.count == 1 ? section.exercises.first?.id : nil
            })
        let visible = blocks.filter { !hidesCompleted || $0.exercises.contains { !completed.contains($0.id) } }
        let byAnchor = Dictionary(uniqueKeysWithValues: visible.map { ($0.id, $0) })
        let sections = ExerciseGroupSection.sections(
            for: RoutineDay(name: "", exercises: visible.map { $0.exercises[0] }))
        Section {
            Toggle("Hide completed", isOn: $hidesCompleted).font(.subheadline).tint(workoutListBlue)
        } header: {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: day.name).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                HStack(spacing: 8) {
                    TrainingProgressMarks(completed: completed.count, total: day.exercises.count)
                    if day.exercises.count == 1 {
                        Text("\(completed.count) of 1 exercise completed")
                    } else {
                        Text("\(completed.count) of \(day.exercises.count) exercises completed")
                    }
                }
                .font(.subheadline).foregroundStyle(.secondary)
            }
            .textCase(nil)
            .foregroundStyle(.primary)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 12, trailing: 0))
        }
        if editMode?.wrappedValue.isEditing == true {
            ForEach(sections) { section in
                let group = section.exercises.compactMap { byAnchor[$0.id] }
                let supersetSection =
                    group.count == 1 && group[0].exercises.count > 1 && wholeSupersetAnchors.contains(group[0].id)
                Section {
                    ForEach(group) { block in
                        let partial = block.exercises.count > 1 && !supersetSection
                        bracketedRow(partial: partial, first: true, last: true) {
                            VStack(alignment: .leading, spacing: 6) {
                                if partial { supersetLabel }
                                ForEach(block.exercises) { exercise in
                                    if !hidesCompleted || !completed.contains(exercise.id) {
                                        memberLabel(
                                            exercise, completed: completed.contains(exercise.id),
                                            partialSuperset: partial)
                                    }
                                }
                            }
                        }
                    }
                    .onMove { offsets, destination in
                        let ids = group.map(\.id)
                        var reordered = ids
                        reordered.move(fromOffsets: offsets, toOffset: destination)
                        apply(.reorderBlocks(original: ids, reordered: reordered, moved: offsets.map { ids[$0] }))
                    }
                } header: {
                    sectionHeading(section, superset: supersetSection)
                }
            }
        } else {
            ForEach(sections) { section in
                let group = section.exercises.compactMap { byAnchor[$0.id] }
                let supersetSection =
                    group.count == 1 && group[0].exercises.count > 1 && wholeSupersetAnchors.contains(group[0].id)
                Section {
                    ForEach(group) { block in
                        let members = block.exercises.filter { !hidesCompleted || !completed.contains($0.id) }
                        let partial = block.exercises.count > 1 && !supersetSection
                        ForEach(members) { exercise in
                            let first = exercise.id == members.first?.id
                            bracketedRow(partial: partial, first: first, last: exercise.id == members.last?.id) {
                                VStack(alignment: .leading, spacing: 3) {
                                    if partial && first {
                                        supersetLabel
                                    }
                                    memberLabel(
                                        exercise, completed: completed.contains(exercise.id), partialSuperset: partial)
                                }
                            }
                            .contentShape(Rectangle())
                            .onLongPressGesture { preview(exercise) }
                            .accessibilityAction(named: Text("View exercise details")) { preview(exercise) }
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                let actions = ExerciseRowAction.available(
                                    for: exercise.id, pending: pending.contains(exercise.id), workout: workout)
                                ForEach(Array(actions.reversed()), id: \.self) { action in
                                    Button {
                                        apply(action.command(for: exercise.id))
                                    } label: {
                                        action.label
                                    }
                                    .labelStyle(.iconOnly)
                                    .tint(action.tint)
                                }
                            }
                        }
                    }
                } header: {
                    sectionHeading(section, superset: supersetSection)
                }
            }
        }
    }

    @ViewBuilder
    private func sectionHeading(_ section: ExerciseGroupSection, superset supersetSection: Bool) -> some View {
        let heading = section.heading(locale: locale)
        if heading != nil || supersetSection {
            HStack(spacing: 5) {
                if supersetSection { Image(systemName: "link").accessibilityHidden(true) }
                if let heading { Text(verbatim: heading) }
                if supersetSection {
                    if heading != nil { Text(verbatim: "·").accessibilityHidden(true) }
                    Text("Superset")
                }
            }.font(.subheadline.weight(.semibold)).textCase(nil)
        }
    }

    private let rowInsets = EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16)

    private var supersetColor: Color {
        colorScheme == .dark ? Color(red: 0.76, green: 0.69, blue: 1) : Color(red: 0.40, green: 0.29, blue: 0.65)
    }

    @ViewBuilder
    private func bracketedRow<Content: View>(
        partial: Bool, first: Bool, last: Bool, @ViewBuilder content: () -> Content
    ) -> some View {
        if partial {
            content()
                .padding(.vertical, 5)
                .padding(.leading, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .leading) {
                    GeometryReader { geometry in
                        Path { path in
                            let endInset: CGFloat = 10
                            let top: CGFloat = first ? endInset : 0
                            let bottom = geometry.size.height - (last ? endInset : 0)
                            path.move(to: CGPoint(x: first ? 7 : 1, y: top))
                            path.addLine(to: CGPoint(x: 1, y: top))
                            path.addLine(to: CGPoint(x: 1, y: bottom))
                            if last { path.addLine(to: CGPoint(x: 7, y: bottom)) }
                        }.stroke(supersetColor, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }.frame(width: 8).allowsHitTesting(false).accessibilityHidden(true)
                }
                .listRowInsets(EdgeInsets(top: 0, leading: rowInsets.leading, bottom: 0, trailing: 16))
        } else {
            content().listRowInsets(rowInsets)
        }
    }

    private var supersetLabel: some View {
        Label("Superset", systemImage: "link").font(.caption.weight(.semibold)).foregroundStyle(supersetColor)
            .accessibilityHidden(true)
    }

    private func memberLabel(_ exercise: ExercisePrescription, completed: Bool, partialSuperset: Bool) -> some View {
        let skipped = workout.skippedExerciseIDs.contains(exercise.id)
        let next = workout.nextSet.flatMap { $0.exercise.id == exercise.id ? $0 : nil }
        let highlight = colorScheme == .dark ? Color.cyan : workoutListBlue
        return HStack(alignment: .center, spacing: 12) {
            Group {
                if skipped {
                    Image(systemName: "forward.end.fill").foregroundStyle(.secondary).accessibilityLabel("Skipped")
                } else if completed {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(colorScheme == .dark ? Color.green : workoutListGreen).accessibilityLabel(
                            "Completed")
                } else if next != nil {
                    Image(systemName: "play.circle.fill").foregroundStyle(highlight).accessibilityHidden(true)
                } else {
                    Image(systemName: "circle").foregroundStyle(.secondary.opacity(0.48)).accessibilityHidden(true)
                }
            }
            .font(.system(size: 20))
            let layout =
                typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
                : AnyLayout(HStackLayout(spacing: 4))
            layout {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: exercise.name).font(.body.weight(next == nil ? .medium : .bold))
                        .foregroundStyle(completed || skipped ? .secondary : .primary)
                        .accessibilityValue(Text("Superset"), isEnabled: partialSuperset)
                    Text(verbatim: detail(for: exercise)).font(.subheadline.monospacedDigit()).foregroundStyle(
                        .secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
                if let next {
                    VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 2) {
                        if workout.timer == nil {
                            Text("Next").font(.caption.weight(.semibold))
                        } else {
                            Text("Current").font(.caption.weight(.semibold))
                        }
                        Text("Set \(next.number) of \(next.count)").font(.caption2)
                    }.foregroundStyle(highlight)
                }
            }
        }.frame(minHeight: 40)
    }

    private func detail(for exercise: ExercisePrescription) -> String {
        var parts = [TrainingDisplayFormat.prescription(exercise, sets: exercise.sets ?? 1, locale: locale)]
        if exercise.perSide { parts.append(String(localized: "Per side", locale: locale)) }
        if let load = exercise.load.value {
            let amount = TrainingDisplayFormat.load(load, locale: locale)
            parts.append(exercise.load.status == .estimated ? "≈ " + amount : amount)
        }
        return parts.joined(separator: "  ·  ")
    }
}

struct DiscardWorkoutConfirmation: ViewModifier {
    @EnvironmentObject private var audio: HoldAudioDelegate
    @Binding var sessionID: UUID?
    let didDiscard: () -> Void
    @State private var failed = false

    func body(content: Content) -> some View {
        content.alert(
            "Discard workout?",
            isPresented: Binding(
                get: { sessionID != nil }, set: { if !$0 { sessionID = nil } }),
            presenting: sessionID
        ) { id in
            Button("Discard workout", role: .destructive) {
                do {
                    _ = try TrainingStorage.openStore().apply(
                        SessionCommand(sessionID: id, action: .discard), clock: SystemWorkoutClock())
                    audio.schedule([])
                    if HealthWorkoutController.shared.workoutID == id { HealthWorkoutController.shared.end() }
                    SessionActivityController.shared.refresh(hideFor: id)
                    didDiscard()
                } catch { failed = true }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Your sets will be removed. Ratings and changes saved as usual will be kept.")
        }
        .alert("Could not discard workout", isPresented: $failed) { Button("OK") {} }
    }
}
