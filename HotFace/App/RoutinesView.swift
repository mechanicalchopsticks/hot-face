import SwiftUI
import TrainingAdapters
import TrainingDomain
import TrainingInterface
import TrainingRepositories

struct RoutinesView: View {
    @Binding var newRoutineGymID: UUID?
    @Environment(\.locale) private var locale
    @State private var archived: [ManualRoutine] = []
    @State private var archiveCandidate: ManualRoutine?
    @State private var openSessionID: UUID?
    @State private var archiveFailed = false
    @State private var gym: GymProfile?
    @State private var routines: [ManualRoutine] = []
    @State private var draft: ManualRoutine?
    @State private var loadFailed = false

    var body: some View {
        NavigationStack {
            Group {
                if loadFailed {
                    ContentUnavailableView {
                        Label("Could not load routines", systemImage: "exclamationmark.triangle")
                    } actions: {
                        Button("Try again", action: reload)
                    }
                } else if let gym {
                    List {
                        Section {
                            if routines.isEmpty && archived.isEmpty {
                                ContentUnavailableView("No routines yet", systemImage: "list.bullet.clipboard")
                            }
                            ForEach(routines) { routine in
                                editableRow(routine)
                            }
                        } header: {
                            Label {
                                Text(verbatim: gym.name)
                            } icon: {
                                Image(systemName: "building.2")
                            }
                            .font(.subheadline).textCase(nil)
                        }
                        if !archived.isEmpty {
                            Section {
                                ForEach(archived) { routine in
                                    HStack(spacing: 12) {
                                        routineSummary(routine)
                                        Button("Copy routine", systemImage: "document.on.document") {
                                            draft = namedCopy(of: routine, locale: locale)
                                        }
                                        .labelStyle(.iconOnly).buttonStyle(.borderless)
                                        .frame(minWidth: 44, minHeight: 44)
                                        .accessibilityValue(Text(verbatim: routine.plan.name))
                                    }
                                }
                            } header: {
                                Text("Archived routines").font(.subheadline.weight(.semibold)).textCase(nil)
                            }
                        }
                    }
                    .listStyle(.insetGrouped).listSectionSpacing(16)
                    .toolbar {
                        Button("Add routine", systemImage: "plus") { draft = newRoutine(in: gym.id) }
                    }
                } else {
                    ContentUnavailableView(
                        "No gym configured", systemImage: "building.2",
                        description: Text("Add a gym in Settings to create a routine."))
                }
            }
            .navigationTitle("Routines")
            .onAppear(perform: reload)
            .onChange(of: newRoutineGymID, initial: true) {
                guard let id = newRoutineGymID else { return }
                reload()
                if gym?.id == id { draft = newRoutine(in: id) }
                newRoutineGymID = nil
            }
            .alert(
                "Archive routine?",
                isPresented: Binding(
                    get: { archiveCandidate != nil }, set: { if !$0 { archiveCandidate = nil } }),
                presenting: archiveCandidate
            ) { routine in
                Button("Cancel", role: .cancel) {}
                Button("Archive routine", role: .destructive) {
                    do {
                        try TrainingStorage.openStore().archiveRoutine(routine)
                        reload()
                    } catch RoutineEditorError.openSession(let id) { openSessionID = id } catch { archiveFailed = true }
                }
            } message: { routine in
                Text(verbatim: routine.plan.name)
            }
            .alert("Could not archive routine", isPresented: $archiveFailed) { Button("OK") {} }
            .resolveOpenSession($openSessionID)
            .sheet(item: $draft, onDismiss: reload) { draft in
                if let gym {
                    RoutineEditor(
                        draft: draft, gym: gym, templates: routines + archived,
                        activates: draft.revision == 0 || routines.count > 1)
                }
            }
        }
    }

    private func editableRow(_ routine: ManualRoutine) -> some View {
        let active = routines.count == 1
        let background =
            active
            ? AnyShapeStyle(Color(red: 0.16, green: 0.30, blue: 0.75).gradient)
            : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground))
        return Button {
            draft = routine
        } label: {
            if active { activeCard(routine) } else { routineSummary(routine) }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: routine.plan.name))
        .accessibilityValue(Text(verbatim: routineDescription(routine, active: active)))
        .listRowBackground(Rectangle().fill(background))
        .swipeActions(allowsFullSwipe: false) {
            Button("Archive routine", systemImage: "archivebox") { archiveCandidate = routine }.tint(.orange)
            Button("Copy routine", systemImage: "document.on.document") {
                draft = namedCopy(of: routine, locale: locale)
            }.tint(.blue)
        }
    }

    private func routineDescription(_ routine: ManualRoutine, active: Bool) -> String {
        guard active else { return routineTotals(routine.plan, locale: locale) }
        return [
            String(localized: "Active routine", locale: locale), routineTotals(routine.plan, locale: locale),
            routine.plan.days.map(\.name).joined(separator: ", "),
        ].joined(separator: ". ")
    }

    private func routineSummary(_ routine: ManualRoutine) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: routine.plan.name).font(.headline)
            Text(verbatim: routineTotals(routine.plan, locale: locale)).font(.subheadline).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
    }

    private func activeCard(_ routine: ManualRoutine) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Active routine", systemImage: "list.bullet.clipboard").font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "pencil").accessibilityHidden(true)
            }.foregroundStyle(.white.opacity(0.9))
            Text(verbatim: routine.plan.name).font(.title2.bold())
            Text(verbatim: routineTotals(routine.plan, locale: locale)).font(.subheadline.weight(.medium))
            Rectangle().fill(.white.opacity(0.32)).frame(height: 1).accessibilityHidden(true)
            Text(verbatim: routine.plan.days.map(\.name).joined(separator: " · ")).font(.subheadline)
        }
        .multilineTextAlignment(.leading).foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6).contentShape(Rectangle())
    }

    private func newRoutine(in gymID: UUID) -> ManualRoutine {
        var routine = ManualRoutine(gymID: gymID)
        let monthAndYear = Self.namingDate.formatted(.dateTime.month(.wide).year().locale(locale))
        routine.plan.name = monthAndYear.prefix(1).uppercased(with: locale) + monthAndYear.dropFirst()
        return routine
    }

    private static var namingDate: Date {
        #if DEBUG && targetEnvironment(simulator)
            if let timestamp = ProcessInfo.processInfo.environment["HOTFACE_UI_TEST_ROUTINE_DATE"],
                let date = try? Date(timestamp, strategy: .iso8601)
            {
                return date
            }
        #endif
        return SystemWorkoutClock().now
    }

    private func reload() {
        do {
            let store = try TrainingStorage.openStore()
            let catalog = try store.gymCatalog()
            gym = catalog.gyms.first { $0.id == catalog.activeGymID }
            routines = try gym.map { try store.editableRoutines(in: $0.id) } ?? []
            archived = try gym.map { try store.archivedRoutines(in: $0.id) } ?? []
            loadFailed = false
        } catch { loadFailed = true }
    }
}

private func exerciseCount(_ count: Int, locale: Locale) -> String {
    count == 1
        ? String(localized: "1 exercise", locale: locale) : String(localized: "\(count) exercises", locale: locale)
}

private func routineTotals(_ plan: RoutinePlan, locale: Locale) -> String {
    let days = plan.days.count
    let dayCount =
        days == 1 ? String(localized: "1 day", locale: locale) : String(localized: "\(days) days", locale: locale)
    let exercises = plan.days.reduce(0) { $0 + $1.exercises.count }
    return "\(dayCount) · \(exerciseCount(exercises, locale: locale))"
}

private func namedCopy(of routine: ManualRoutine, locale: Locale) -> ManualRoutine {
    var copy = routine.copy()
    copy.plan.name = String(localized: LocalizedStringResource("Copy of \(routine.plan.name)", locale: locale))
    return copy
}

private enum EditorRoute: Hashable {
    case defaults
    case day(UUID)
    case exercise(day: UUID, exercise: UUID)
}

func formattedRest(_ seconds: TimeInterval, locale: Locale) -> String {
    if let whole = Int(exactly: seconds) {
        return TrainingDisplayFormat.duration(seconds: whole, locale: locale)
    }
    return String(localized: "\(seconds.formatted(.number.locale(locale))) s", locale: locale)
}

struct RoutineExerciseSummary: View {
    @Environment(\.locale) private var locale
    let exercise: ExercisePrescription
    let sets: Int

    var body: some View {
        let segment = exercise.segments.count == 1 ? exercise.segments.first : nil
        let detail =
            segment.map {
                "\(sets.formatted(.number.locale(locale))) × \(workoutSegmentLabel($0, locale: locale))"
            } ?? TrainingDisplayFormat.prescription(exercise, sets: sets, locale: locale)
        return VStack(alignment: .leading, spacing: 3) {
            Group {
                if exercise.name.isEmpty { Text("Unnamed exercise") } else { Text(verbatim: exercise.name) }
            }.font(.body.weight(.semibold))
            Text(verbatim: detail).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
        }
    }
}

private struct EditorNameCard: View {
    let title: LocalizedStringKey
    @Binding var name: String
    let summary: String
    @FocusState private var editingName: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Button {
                    editingName = true
                } label: {
                    Image(systemName: "pencil").frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text(title))
            }
            .font(.subheadline.weight(.semibold))
            TextField(title, text: $name)
                .focused($editingName)
                .font(.title.bold()).tint(.white).submitLabel(.done)
            Text(verbatim: summary).font(.subheadline.weight(.medium))
        }
        .foregroundStyle(.white).padding(.vertical, 6)
        .listRowBackground(Rectangle().fill(Color(red: 0.16, green: 0.30, blue: 0.75).gradient))
    }
}

private struct RoutineEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State var draft: ManualRoutine
    let gym: GymProfile
    let templates: [ManualRoutine]
    let activates: Bool
    @State private var openSessionID: UUID?
    @State private var daysEditMode: EditMode = .inactive
    @State private var path: [EditorRoute] = []
    @State private var history: GymLoadHistory?
    @State private var historyFailed = false
    @State private var errorMessage: LocalizedStringKey?

    var body: some View {
        NavigationStack(path: $path) {
            Form {
                Section {
                    EditorNameCard(
                        title: "Routine name", name: $draft.plan.name,
                        summary: routineTotals(draft.plan, locale: locale))
                }
                if draft.revision == 0 && draft.plan.days.isEmpty && !templates.isEmpty {
                    Menu("Copy from routine") {
                        ForEach(templates) { routine in
                            Button {
                                draft = namedCopy(of: routine, locale: locale)
                            } label: {
                                Text(verbatim: routine.plan.name)
                            }
                        }
                    }
                }
                Section {
                    ForEach(draft.plan.days) { day in
                        NavigationLink(value: EditorRoute.day(day.id)) {
                            LabeledContent {
                                Text(verbatim: exerciseCount(day.exercises.count, locale: locale)).font(.subheadline)
                            } label: {
                                if day.name.isEmpty { Text("Unnamed day") } else { Text(verbatim: day.name) }
                            }
                        }
                    }
                    .onMove { draft.plan.days.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { draft.plan.days.remove(atOffsets: $0) }
                    Button("Add day", systemImage: "plus") {
                        let number = draft.plan.days.count + 1
                        let name = String(localized: LocalizedStringResource("Day \(number)", locale: locale))
                        let day = RoutineDay(name: name, exercises: [])
                        draft.plan.days.append(day)
                        path.append(.day(day.id))
                    }
                } header: {
                    HStack {
                        Text("Days")
                        Spacer()
                        if !draft.plan.days.isEmpty { EditButton() }
                    }
                }
                Section("Routine defaults") {
                    NavigationLink(value: EditorRoute.defaults) {
                        Label {
                            VStack(alignment: .leading, spacing: 4) {
                                if draft.plan.defaultSets == 1 {
                                    Text("1 set").font(.headline)
                                } else {
                                    Text("\(draft.plan.defaultSets) sets").font(.headline)
                                }
                                LabeledContent(
                                    "Between sets", value: formattedRest(draft.plan.restBetweenSets, locale: locale))
                                LabeledContent(
                                    "Between exercises",
                                    value: formattedRest(draft.plan.restBetweenExercises, locale: locale))
                            }
                            .font(.subheadline).monospacedDigit()
                        } icon: {
                            Image(systemName: "slider.horizontal.3")
                        }.labelStyle(ExerciseEditorLabelStyle())
                    }.accessibilityIdentifier("routineDefaults")
                }
            }
            .listSectionSpacing(16)
            .environment(\.editMode, $daysEditMode)
            .task {
                guard draft.revision == 0 else { return }
                do { history = try TrainingStorage.openStore().loadHistory(in: gym.id) } catch { historyFailed = true }
            }
            .alert("Could not load previous weights", isPresented: $historyFailed) { Button("OK") {} }
            .navigationTitle("Edit routine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if activates { Button("Save and activate", action: save) } else { Button("Save", action: save) }
                }
            }
            .navigationDestination(for: EditorRoute.self) { route in
                switch route {
                case .defaults:
                    defaultsEditor
                case .day(let id):
                    if let day = $draft.plan.days.first(where: { $0.wrappedValue.id == id }) {
                        dayEditor(day)
                    }
                case .exercise(let dayID, let exerciseID):
                    if let day = $draft.plan.days.first(where: { $0.wrappedValue.id == dayID }),
                        let exercise = day.exercises.first(where: { $0.wrappedValue.id == exerciseID })
                    {
                        ExerciseEditor(day: day, exercise: exercise, gym: gym, defaults: draft.plan, history: history)
                    }
                }
            }
            .resolveOpenSession($openSessionID)
            .alert(
                "Could not save routine",
                isPresented: Binding(
                    get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                if let errorMessage { Text(errorMessage) }
            }
        }
    }

    private var defaultsEditor: some View {
        Form {
            Section {
                Stepper(value: $draft.plan.defaultSets, in: 1...Int.max) {
                    LabeledContent {
                        Text(draft.plan.defaultSets, format: .number).monospacedDigit()
                    } label: {
                        Label("Sets", systemImage: "square.stack").labelStyle(ExerciseEditorLabelStyle())
                    }
                }
                .accessibilityIdentifier("routineSetCount")
            } header: {
                Text(verbatim: draft.plan.name).textCase(nil)
            }
            Section("Rests") {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "timer").accessibilityHidden(true)
                    RestStepper(title: "Between sets", seconds: $draft.plan.restBetweenSets)
                }
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "hourglass").accessibilityHidden(true)
                    RestStepper(title: "Between exercises", seconds: $draft.plan.restBetweenExercises)
                }
            }
        }
        .navigationTitle("Sets and rest")
        .navigationBarTitleDisplayMode(.large)
    }

    private func exerciseRow(_ exercise: ExercisePrescription) -> some View {
        let sets = draft.plan.setCount(for: exercise)
        let segment = exercise.segments.count == 1 ? exercise.segments.first : nil
        let symbol =
            switch segment {
            case .repetitions: "repeat"
            case .seconds: "timer"
            case .toFailure: "flag.checkered"
            case nil: "square.stack"
            }
        return Label {
            RoutineExerciseSummary(exercise: exercise, sets: sets)
        } icon: {
            Image(systemName: symbol)
        }.labelStyle(ExerciseEditorLabelStyle())
    }

    private func dayEditor(_ day: Binding<RoutineDay>) -> some View {
        Form {
            Section {
                EditorNameCard(
                    title: "Day name", name: day.name,
                    summary: exerciseCount(day.wrappedValue.exercises.count, locale: locale))
            }
            ForEach(ExerciseGroupSection.sections(for: day.wrappedValue)) { section in
                Section {
                    ForEach(section.exercises) { exercise in
                        NavigationLink(value: EditorRoute.exercise(day: day.wrappedValue.id, exercise: exercise.id)) {
                            exerciseRow(exercise)
                        }
                    }
                    .onMove { section.move($0, to: $1, in: &day.wrappedValue) }
                    .onDelete { section.delete($0, from: &day.wrappedValue) }
                } header: {
                    if let heading = section.heading(locale: locale) {
                        Text(verbatim: heading).textCase(nil)
                    } else {
                        Text("Exercises")
                    }
                }
            }
            let supersets = Dictionary(
                grouping: day.wrappedValue.exercises.compactMap { exercise in
                    exercise.supersetID.map { (id: $0, name: exercise.name) }
                }, by: \.id)
            let groups = supersets.keys.sorted { $0.uuidString < $1.uuidString }
            Section {
                Button("Add exercise", systemImage: "plus") {
                    let exercise = ExercisePrescription(name: "", segments: [.repetitions(10)])
                    day.wrappedValue.exercises.append(exercise)
                    path.append(.exercise(day: day.wrappedValue.id, exercise: exercise.id))
                }
                if day.wrappedValue.exercises.count >= 2 || !groups.isEmpty {
                    NavigationLink {
                        SupersetEditor(
                            day: day.wrappedValue, available: day.wrappedValue.exercises,
                            defaultSets: draft.plan.defaultSets,
                            roundRest: draft.plan.restBetweenSets, finalRest: draft.plan.restBetweenExercises,
                            isWorkout: false
                        ) { edit, _ in try day.wrappedValue.apply(edit, defaultSets: draft.plan.defaultSets) }
                    } label: {
                        Label("Supersets", systemImage: "link")
                    }
                }
            }
            if !groups.isEmpty {
                Section("Superset rests") {
                    ForEach(groups, id: \.self) { id in
                        NavigationLink {
                            SupersetRestEditor(
                                settings: Binding(
                                    get: { day.wrappedValue.supersetRests[id] ?? SupersetRest() },
                                    set: { day.wrappedValue.supersetRests[id] = $0 }),
                                defaultRoundRest: draft.plan.restBetweenSets,
                                defaultFinalRest: draft.plan.restBetweenExercises)
                        } label: {
                            Text(verbatim: supersets[id, default: []].map(\.name).joined(separator: " + "))
                        }
                    }
                }
            }
        }
        .listSectionSpacing(16)
        .navigationTitle("Edit day")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
    }

    private func save() {
        do {
            try TrainingStorage.openStore().saveRoutine(draft)
            dismiss()
        } catch RoutineEditorError.openSession(let id) {
            openSessionID = id
        } catch RoutineEditorError.incompletePlan {
            errorMessage =
                "Name the routine, each day and each exercise. Add at least one day, an exercise per day and a segment per exercise."
        } catch RoutineEditorError.changedRoutine {
            errorMessage = "This routine changed. Reopen it to edit the latest version."
        } catch is SupersetError {
            errorMessage = "Use the same set count for all members of a superset."
        } catch {
            errorMessage = "Try saving the routine again."
        }
    }
}

extension View {
    func resolveOpenSession(_ sessionID: Binding<UUID?>) -> some View {
        modifier(OpenSessionAlert(sessionID: sessionID))
    }
}

private struct OpenSessionAlert: ViewModifier {
    @Binding var sessionID: UUID?
    @State private var finishFailed = false

    func body(content: Content) -> some View {
        content.alert(
            "Workout in progress",
            isPresented: Binding(
                get: { sessionID != nil }, set: { if !$0 { sessionID = nil } }), presenting: sessionID
        ) { id in
            Button("Keep training", role: .cancel) {}
            Button("Finish workout") {
                do {
                    _ = try TrainingStorage.openStore().apply(
                        SessionCommand(sessionID: id, action: .finish), clock: SystemWorkoutClock())
                    SessionActivityController.shared.refresh()
                } catch { finishFailed = true }
            }
        } message: {
            _ in
            Text("Finish the workout before changing gyms or routines. Your completed sets will be kept.")
        }
        .alert("Could not finish workout", isPresented: $finishFailed) { Button("OK") {} }
    }
}
