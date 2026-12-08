import SwiftUI
import TrainingDomain
import TrainingInterface
import TrainingRepositories

struct ExerciseEditorLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon.font(.body.weight(.semibold)).foregroundStyle(.tint)
                .frame(width: 32, height: 32)
                .background(.tint.opacity(0.10), in: .rect(cornerRadius: 9))
                .accessibilityHidden(true)
            configuration.title
        }
    }
}

struct ExerciseEditor: View {
    @Binding var day: RoutineDay
    @Binding var exercise: ExercisePrescription
    let gym: GymProfile
    let defaults: RoutinePlan
    let history: GymLoadHistory?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var editingName: Bool
    @State private var creatingGroup = false
    @State private var groupName = ""

    var body: some View {
        Form {
            Section {
                summary
                    .listRowBackground(
                        Rectangle().fill(Color(red: 0.16, green: 0.30, blue: 0.75).gradient))
            }
            Section {
                NavigationLink {
                    details
                } label: {
                    LabeledContent {
                        if let group = exercise.group { Text(verbatim: group) }
                    } label: {
                        Label("Exercise details", systemImage: "text.alignleft").labelStyle(ExerciseEditorLabelStyle())
                    }
                }
            }
            Section {
                Toggle("Per side", isOn: $exercise.perSide)
                    .listRowInsets(EdgeInsets(top: 6, leading: 15, bottom: 6, trailing: 15))
                    .listRowSeparator(.hidden, edges: .bottom)
                ForEach(exercise.segments.indices, id: \.self) { index in
                    segmentRow(index)
                        .listRowInsets(EdgeInsets(top: 12, leading: 15, bottom: 12, trailing: 15))
                        .listRowSeparator(.hidden)
                }
                .onDelete { exercise.segments.remove(atOffsets: $0) }
                .onMove { exercise.segments.move(fromOffsets: $0, toOffset: $1) }
                Button("Add segment", systemImage: "plus") {
                    exercise.segments.append(exercise.segments.last ?? .repetitions(8))
                }
                .listRowInsets(EdgeInsets(top: 0, leading: 15, bottom: 0, trailing: 15))
                .listRowSeparator(.hidden, edges: .top)
                .frame(minHeight: 44)
            } header: {
                Label("Segments in each set", systemImage: "repeat")
            }
            if let holds = exercise.timedHolds, holds.count > 1 {
                Section("Hold timing") {
                    DurationPicker(
                        "Pause between holds",
                        seconds: Binding(
                            get: { exercise.pauseBetweenHolds ?? 0 }, set: { exercise.pauseBetweenHolds = $0 }),
                        range: 0...600)
                    Toggle(
                        "Start next hold automatically",
                        isOn: Binding(
                            get: { exercise.automaticallyStartsHolds ?? false },
                            set: { exercise.automaticallyStartsHolds = $0 }))
                }
            }
            Section {
                let assigned = gym.equipment(withID: exercise.equipmentID)
                if exercise.equipmentID != nil && assigned == nil {
                    Label(
                        "Assigned equipment was deleted. Choose a replacement.", systemImage: "exclamationmark.triangle"
                    )
                }
                Picker(
                    selection: Binding(
                        get: { assigned?.id },
                        set: { gym.assignEquipment($0, to: &exercise) })
                ) {
                    Text("None").tag(nil as UUID?)
                    Section("Generic equipment") {
                        ForEach(gym.genericEquipment) { Text($0.kind.title).tag(Optional($0.id)) }
                    }
                    let choices = gym.assignableEquipment(keeping: exercise.equipmentID)
                    if !choices.isEmpty {
                        Section("Specific equipment") {
                            ForEach(choices) { Text(verbatim: $0.name).tag(Optional($0.id)) }
                        }
                    }
                } label: {
                    Label("Equipment", systemImage: "dumbbell").labelStyle(ExerciseEditorLabelStyle())
                }
                if assigned?.kind == .band {
                    NavigationLink {
                        BandColorPicker(selection: $exercise.bandColor)
                    } label: {
                        LabeledContent {
                            BandColorLabel(color: exercise.bandColor)
                        } label: {
                            Label("Band color", systemImage: "swatchpalette").labelStyle(ExerciseEditorLabelStyle())
                        }
                    }
                }
                if let equipment = assigned,
                    equipment.kind != .band || !equipment.availableLoads.isEmpty || exercise.load.value != nil
                {
                    NavigationLink {
                        ExerciseLoadEditor(
                            exerciseName: exercise.name, load: $exercise.load, gym: gym, equipment: equipment)
                    } label: {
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
                            Label("Usual load", systemImage: "scalemass").labelStyle(ExerciseEditorLabelStyle())
                        }
                    }
                } else if let current = exercise.load.value {
                    LabeledContent("Usual load", value: TrainingDisplayFormat.load(current, locale: locale))
                    Button("Clear load") { exercise.load = .undefined }
                }
                if let previous = history?.suggestion(for: exercise) {
                    NavigationLink("Review previous load") {
                        HistoricalLoadReview(
                            previous: previous, exercise: $exercise, sets: defaults.setCount(for: exercise),
                            locale: locale)
                    }
                }
                NavigationLink {
                    setSettings
                } label: {
                    LabeledContent {
                        let rest = Duration.seconds(exercise.restBetweenSets ?? defaults.restBetweenSets)
                        Text(
                            verbatim:
                                "\(defaults.setCount(for: exercise).formatted(.number.locale(locale))) · \(rest.formatted(.time(pattern: .minuteSecond).locale(locale)))"
                        )
                    } label: {
                        Label("Sets and rest", systemImage: "timer").labelStyle(ExerciseEditorLabelStyle())
                    }
                }
            }
        }
        .listSectionSpacing(12)
        .navigationTitle("Edit exercise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Group {
                    if let group = exercise.group { Text(verbatim: group) } else { Text("No group") }
                }.font(.subheadline.weight(.semibold))
                Spacer()
                Button {
                    editingName = true
                } label: {
                    Image(systemName: "pencil").frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Exercise name")
            }
            TextField(
                "Exercise name", text: $exercise.name,
                prompt: Text("Exercise name").foregroundStyle(.white.opacity(0.85))
            )
            .font(.largeTitle.bold())
            .focused($editingName)
            .submitLabel(.done)
            .tint(.white)
            Text(
                verbatim: TrainingDisplayFormat.prescription(
                    exercise, sets: defaults.setCount(for: exercise), locale: locale)
            )
            .font(.headline.monospacedDigit())
        }
        .foregroundStyle(.white)
        .padding(.vertical, 5)
    }

    private var details: some View {
        Form {
            Picker(
                "Exercise group",
                selection: Binding(get: { exercise.group }, set: { day.assignGroup($0, to: exercise.id) })
            ) {
                Text("No group").tag(nil as String?)
                ForEach(day.groupNames, id: \.self) { Text(verbatim: $0).tag(Optional($0)) }
            }
            Button("Create group…") {
                groupName = ""
                creatingGroup = true
            }
            TextField("Variant (optional)", text: text($exercise.variant))
            TextField("Instructions (optional)", text: text($exercise.instructions), axis: .vertical)
            TextField("Station (optional)", text: text($exercise.station))
        }
        .alert("Create group", isPresented: $creatingGroup) {
            TextField("Group name", text: $groupName)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                if !groupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    day.assignGroup(groupName, to: exercise.id)
                }
            }
        }
        .navigationTitle("Exercise details")
    }

    private var setSettings: some View {
        Form {
            WeightProgressionPicker()
            Toggle(
                "Custom set count",
                isOn: Binding(
                    get: { exercise.sets != nil },
                    set: { exercise.sets = $0 ? defaults.setCount(for: exercise) : nil }))
            if exercise.sets != nil {
                Stepper(
                    "Sets: \(defaults.setCount(for: exercise))",
                    value: Binding(get: { defaults.setCount(for: exercise) }, set: { exercise.sets = $0 }),
                    in: 1...Int.max)
            }
            RestOverrideEditor(
                "Custom rest between sets", title: "Between sets", value: $exercise.restBetweenSets,
                inherited: defaults.restBetweenSets)
            RestOverrideEditor(
                "Custom rest after exercise", title: "After exercise", value: $exercise.restAfterExercise,
                inherited: defaults.restBetweenExercises)
        }
        .navigationTitle("Sets and rest")
    }

    private func text(_ value: Binding<String?>) -> Binding<String> {
        Binding(get: { value.wrappedValue ?? "" }, set: { value.wrappedValue = $0.isEmpty ? nil : $0 })
    }

    private enum SegmentKind: String, CaseIterable {
        case repetitions, seconds, toFailure

        func segment(quantity: Int?) -> ExerciseSegment {
            switch self {
            case .repetitions: .repetitions(quantity ?? 8)
            case .seconds: .seconds(min(3600, quantity ?? 30))
            case .toFailure: .toFailure
            }
        }
    }

    private func segmentRow(_ index: Int) -> some View {
        let kind: SegmentKind
        let quantity: Int?
        switch exercise.segments[index] {
        case .repetitions(let count):
            kind = .repetitions
            quantity = count
        case .seconds(let seconds):
            kind = .seconds
            quantity = seconds
        case .toFailure:
            kind = .toFailure
            quantity = nil
        }
        return VStack(alignment: .leading, spacing: 10) {
            segmentSelector(selection: kind) { newKind in
                exercise.segments[index] = newKind.segment(quantity: quantity)
            }
            if let quantity, kind == .seconds {
                DurationPicker(
                    "Duration", seconds: Binding(get: { quantity }, set: { exercise.segments[index] = .seconds($0) }),
                    range: 1...3600)
            } else if let quantity {
                VStack(alignment: .leading) {
                    Text("Repetitions").accessibilityHidden(true)
                    HStack {
                        Text(quantity, format: .number).fontWeight(.semibold).monospacedDigit().accessibilityHidden(
                            true)
                        Spacer()
                        Stepper(
                            "Reps: \(quantity)",
                            value: Binding(
                                get: { quantity },
                                set: { exercise.segments[index] = .repetitions($0) }),
                            in: 1...Int.max
                        ).labelsHidden()
                    }
                }
            }
        }
    }

    private func segmentSelector(selection: SegmentKind, select: @escaping (SegmentKind) -> Void) -> some View {
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            ForEach(SegmentKind.allCases, id: \.self) { kind in
                Button {
                    if selection != kind { select(kind) }
                } label: {
                    Group {
                        switch kind {
                        case .repetitions: Text("Repetitions")
                        case .seconds: Text("Seconds")
                        case .toFailure: Text(TrainingDisplayFormat.toFailure(locale: locale))
                        }
                    }
                    .font(.subheadline.weight(selection == kind ? .semibold : .regular))
                    .foregroundStyle(selection == kind ? Color.accentColor : Color.primary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        selection == kind ? Color(uiColor: .tertiarySystemBackground) : .clear,
                        in: .rect(cornerRadius: 9)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == kind ? .isSelected : [])
                .accessibilityIdentifier("segmentType.\(kind.rawValue)")
            }
        }
        .padding(3)
        .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 12))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Segment type")
    }
}

private struct BandColorPicker: View {
    @Binding var selection: ResistanceBandColor?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            option(nil)
            ForEach(ResistanceBandColor.allCases, id: \.self) { option($0) }
        }
        .navigationTitle("Band color")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func option(_ color: ResistanceBandColor?) -> some View {
        Button {
            selection = color
            dismiss()
        } label: {
            HStack {
                BandColorLabel(color: color).foregroundStyle(.primary)
                Spacer()
                if color == selection { Image(systemName: "checkmark").accessibilityHidden(true) }
            }
        }
        .accessibilityAddTraits(color == selection ? .isSelected : [])
    }
}

struct BandColorLabel: View {
    let color: ResistanceBandColor?

    var body: some View {
        if let color {
            HStack {
                Circle()
                    .fill(color.swatch)
                    .overlay { Circle().strokeBorder(.secondary, lineWidth: 1) }
                    .frame(width: 18, height: 18)
                    .accessibilityHidden(true)
                Text(color.title)
            }
        } else {
            Text("No band selected")
        }
    }
}

extension ResistanceBandColor {
    fileprivate var title: LocalizedStringKey {
        switch self {
        case .red: "Red"
        case .orange: "Orange"
        case .yellow: "Yellow"
        case .green: "Green"
        case .blue: "Blue"
        case .purple: "Purple"
        case .brown: "Brown"
        case .pink: "Pink"
        case .lightBlue: "Light blue"
        case .white: "White"
        case .lightGray: "Light gray"
        case .darkGray: "Dark gray"
        case .black: "Black"
        }
    }

    fileprivate var swatch: Color {
        switch self {
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .blue: .blue
        case .purple: .purple
        case .brown: .brown
        case .pink: Color(red: 1, green: 0.55, blue: 0.75)
        case .lightBlue: Color(red: 0.38, green: 0.75, blue: 0.95)
        case .white: .white
        case .lightGray: Color(white: 0.78)
        case .darkGray: Color(white: 0.30)
        case .black: .black
        }
    }
}

private struct HistoricalLoadReview: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var editingWeight: Bool
    let previous: HistoricalLoad
    @Binding var exercise: ExercisePrescription
    let sets: Int
    let locale: Locale
    @State private var amount: String

    init(previous: HistoricalLoad, exercise: Binding<ExercisePrescription>, sets: Int, locale: Locale) {
        self.previous = previous
        self._exercise = exercise
        self.sets = sets
        self.locale = locale
        _amount = State(initialValue: TrainingDisplayFormat.editableWeight(previous.load.amount, locale: locale))
    }

    var body: some View {
        Form {
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: exercise.name).font(.headline)
                        HStack {
                            if previous.load.representation == .perImplement
                                || (previous.load.representation == .combined && previous.load.implementCount > 1)
                            {
                                if previous.load.implementCount == 1 {
                                    Text("1 dumbbell")
                                } else {
                                    Text("\(previous.load.implementCount) dumbbells")
                                }
                                Text("·").accessibilityHidden(true)
                            }
                            Text(previous.load.representation.title)
                        }.font(.subheadline).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "dumbbell")
                }.labelStyle(ExerciseEditorLabelStyle())
            }
            Section {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Previous prescription").font(.headline)
                        prescription(previous.exercise, sets: previous.exercise.sets ?? 1)
                        Text(verbatim: TrainingDisplayFormat.load(previous.load, locale: locale))
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("New prescription").font(.headline)
                        prescription(exercise, sets: sets)
                        weightField
                    }
                } else {
                    Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 12) {
                        GridRow {
                            Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                            Text("Previous").accessibilityLabel("Previous prescription")
                            Text("New").foregroundStyle(.tint).accessibilityLabel("New prescription")
                        }.font(.subheadline.weight(.semibold))
                        Divider().gridCellUnsizedAxes(.horizontal)
                        GridRow {
                            Text(prescriptionTitle).foregroundStyle(.secondary)
                            prescription(previous.exercise, sets: previous.exercise.sets ?? 1)
                            prescription(exercise, sets: sets)
                        }
                        Divider().gridCellUnsizedAxes(.horizontal)
                        GridRow {
                            Text("Weight").foregroundStyle(.secondary)
                            Text(verbatim: TrainingDisplayFormat.load(previous.load, locale: locale))
                            weightField
                        }
                    }.font(.subheadline).monospacedDigit().padding(.vertical, 6)
                }
            } footer: {
                Label {
                    HStack(spacing: 4) {
                        Text("Previous workout")
                        Text(verbatim: "·")
                        Text(verbatim: TrainingDisplayFormat.date(previous.performedAt, locale: locale))
                    }
                } icon: {
                    Image(systemName: "calendar")
                }
            }
            if previous.station != nil || previous.exercise.instructions != nil {
                Section("Previous workout") {
                    if let station = previous.station { LabeledContent("Station", value: station) }
                    if let instructions = previous.exercise.instructions {
                        LabeledContent("Instructions", value: instructions)
                    }
                }
            }
            Section {
                let weight = TrainingDisplayFormat.parseWeight(amount, locale: locale)
                Button {
                    if let weight {
                        exercise.load = previous.confirmed(amount: weight)
                        dismiss()
                    }
                } label: {
                    Text("Confirm load").fontWeight(.semibold).frame(maxWidth: .infinity, minHeight: 34)
                }.buttonStyle(.borderedProminent).disabled(weight == nil)
                Button("Leave undefined") { dismiss() }.frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets())
        }
        .listSectionSpacing(14)
        .navigationTitle("Review previous load")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var prescriptionTitle: LocalizedStringKey {
        if previous.exercise.segments.count == 1, case .repetitions = previous.exercise.segments.first,
            exercise.segments.count == 1, case .repetitions = exercise.segments.first
        {
            return "Sets × reps"
        }
        return "Prescription"
    }

    private func prescription(_ item: ExercisePrescription, sets: Int) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: TrainingDisplayFormat.prescription(item, sets: sets, locale: locale))
            if item.perSide { Text("Per side").font(.caption).foregroundStyle(.secondary) }
        }
    }

    private var weightField: some View {
        HStack(spacing: 3) {
            TextField("Weight", text: $amount)
                .keyboardType(.decimalPad).focused($editingWeight)
                .accessibilityLabel("New weight").accessibilityValue(
                    Text(verbatim: "\(amount) \(previous.load.unit.rawValue)"))
            Text(verbatim: previous.load.unit.rawValue)
            Image(systemName: "pencil").font(.caption).foregroundStyle(.tint).accessibilityHidden(true)
        }
        .padding(.horizontal, 8).frame(minWidth: 78, minHeight: 44)
        .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 9))
        .onTapGesture { editingWeight = true }
    }
}

struct SupersetRestEditor: View {
    @Binding var settings: SupersetRest
    let defaultRoundRest: TimeInterval
    let defaultFinalRest: TimeInterval

    var body: some View {
        Form {
            SupersetRestCard(
                title: "Between rounds", symbol: "repeat", toggleLabel: "Custom rest between rounds",
                value: $settings.restBetweenRounds, inherited: defaultRoundRest)
            SupersetRestCard(
                title: "After superset", symbol: "timer", toggleLabel: "Custom rest after superset",
                value: $settings.restAfterSuperset, inherited: defaultFinalRest)
        }
        .navigationTitle("Superset rests")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SupersetRestCard: View {
    @Environment(\.locale) private var locale
    let title: LocalizedStringKey
    let symbol: String
    let toggleLabel: LocalizedStringKey
    @Binding var value: TimeInterval?
    let inherited: TimeInterval

    var body: some View {
        Section {
            LabeledContent {
                Text(verbatim: formattedRest(value ?? inherited, locale: locale))
                    .font(.headline.monospacedDigit()).foregroundStyle(.primary)
            } label: {
                Label(title, systemImage: symbol).font(.headline).labelStyle(ExerciseEditorLabelStyle())
            }
            Toggle("Customize", isOn: Binding(get: { value != nil }, set: { value = $0 ? inherited : nil }))
                .tint(.accentColor)
                .accessibilityLabel(Text(toggleLabel))
            if value != nil {
                RestStepper(title: "Duration", seconds: Binding(get: { value ?? inherited }, set: { value = $0 }))
            } else {
                Text("Uses the routine rest.").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}

private struct RestOverrideEditor: View {
    let toggle: LocalizedStringKey
    let title: LocalizedStringKey
    @Binding var value: TimeInterval?
    let inherited: TimeInterval

    init(
        _ toggle: LocalizedStringKey, title: LocalizedStringKey, value: Binding<TimeInterval?>, inherited: TimeInterval
    ) {
        self.toggle = toggle
        self.title = title
        self._value = value
        self.inherited = inherited
    }

    var body: some View {
        Toggle(toggle, isOn: Binding(get: { value != nil }, set: { value = $0 ? inherited : nil }))
        if value != nil {
            RestStepper(title: title, seconds: Binding(get: { value ?? inherited }, set: { value = $0 }))
        }
    }
}

struct RestStepper: View {
    @Environment(\.locale) private var locale
    let title: LocalizedStringKey
    @Binding var seconds: TimeInterval

    var body: some View {
        if let wholeSeconds = Int(exactly: seconds) {
            DurationPicker(
                title, seconds: Binding(get: { wholeSeconds }, set: { seconds = Double($0) }), range: 0...600)
        } else {
            // Older routines can store a rest that cannot be expressed in whole seconds.
            Menu {
                ForEach(0...10, id: \.self) { minute in
                    Button(TrainingDisplayFormat.duration(seconds: minute * 60, locale: locale)) {
                        seconds = Double(minute * 60)
                    }
                }
            } label: {
                LabeledContent(title) { Text("\(seconds.formatted(.number)) s") }
            }
        }
    }
}
