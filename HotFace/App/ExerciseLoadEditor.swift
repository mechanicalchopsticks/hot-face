import SwiftUI
import TrainingApplication
import TrainingDomain
import TrainingInterface
import TrainingPresentation

struct ExerciseLoadEditor: View {
    let exerciseName: String
    @Binding var load: PrescribedLoad
    let gym: GymProfile
    let equipment: EquipmentDescription
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editor: ExerciseLoadEditorState

    init(exerciseName: String, load: Binding<PrescribedLoad>, gym: GymProfile, equipment: EquipmentDescription) {
        self.exerciseName = exerciseName
        self._load = load
        self.gym = gym
        self.equipment = equipment
        _editor = State(initialValue: ExerciseLoadEditorState(load: load.wrappedValue, equipment: equipment))
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        if exerciseName.isEmpty { Text("Unnamed exercise") } else { Text(verbatim: exerciseName) }
                        Spacer()
                        Image(systemName: "scalemass").accessibilityHidden(true)
                    }.font(.subheadline.weight(.semibold))
                    Group {
                        if let current = load.value {
                            Text(verbatim: TrainingDisplayFormat.load(current, locale: locale))
                        } else {
                            Text("Undefined")
                        }
                    }.font(.largeTitle.bold().monospacedDigit())
                    Text(editor.representation.title).font(.subheadline.weight(.medium))
                }
                .padding(.vertical, 5)
                .foregroundStyle(.white)
                .listRowBackground(Rectangle().fill(Color(red: 0.16, green: 0.30, blue: 0.75).gradient))
            }
            Section {
                if equipment.kind == .dumbbell {
                    Picker(
                        "Dumbbells used",
                        selection: Binding(get: { editor.count }, set: { editor.changeCount($0, load: &load) })
                    ) {
                        Text("1").tag(1)
                        Text("2").tag(2)
                    }
                }
                Picker(
                    "Load representation",
                    selection: Binding(
                        get: { editor.representation }, set: { editor.changeRepresentation($0, load: &load) })
                ) {
                    ForEach(editor.representations, id: \.self) { Text($0.title).tag($0) }
                }
                if editor.representations.contains(.totalAdded), equipment.baseWeight == nil {
                    Text("Set the equipment’s base weight in Settings to see the total including equipment.")
                        .font(.footnote)
                }
                if let current = load.value {
                    Toggle(
                        "Estimated load",
                        isOn: Binding(
                            get: {
                                if case .estimated = load { return true }
                                return false
                            }, set: { load = $0 ? .estimated(current) : .confirmed(current) }))
                }
            }
            Section {
                let options: [ExerciseLoad?] =
                    [nil]
                    + gym.loadOptions(for: equipment.id, dumbbellCount: editor.count)
                    .compactMap { editor.displayed($0, as: editor.representation) }
                let columns = typeSize.isAccessibilitySize ? 1 : 2
                ForEach(0..<((options.count + columns - 1) / columns), id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(0..<columns, id: \.self) { column in
                            let index = row * columns + column
                            if index < options.count {
                                optionTile(options[index])
                            } else {
                                Color.clear.frame(maxWidth: .infinity).accessibilityHidden(true)
                            }
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 4, leading: 1, bottom: 4, trailing: 1))
                }
            } header: {
                Text("Available loads").textCase(nil)
            }
        }
        .listSectionSpacing(14)
        .navigationTitle("Usual load")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func optionTile(_ option: ExerciseLoad?) -> some View {
        let selected = load.value == option
        let shape = RoundedRectangle(cornerRadius: 11)
        return Button {
            load = option.map(PrescribedLoad.confirmed) ?? .undefined
        } label: {
            HStack {
                if let option {
                    Text(verbatim: TrainingDisplayFormat.load(option, locale: locale)).monospacedDigit()
                } else {
                    Text("Undefined")
                }
                Spacer(minLength: 4)
                if selected { Image(systemName: "checkmark.circle.fill").accessibilityHidden(true) }
            }
            .fontWeight(selected ? .semibold : .regular)
            .foregroundStyle(selected ? Color.accentColor : .primary)
            .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 44)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: shape)
            .overlay {
                shape.fill(selected ? Color.accentColor.opacity(0.08) : .clear)
                    .strokeBorder(
                        selected ? Color.accentColor : Color(uiColor: .separator).opacity(0.5),
                        lineWidth: selected ? 1.5 : 0.5)
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

}

extension ExerciseLoad.Representation {
    var title: LocalizedStringKey {
        switch self {
        case .perImplement: "Per dumbbell"
        case .combined: "Total weight"
        case .perSide: "Added per side"
        case .totalAdded: "Total added"
        case .includingEquipment: "Including equipment"
        }
    }
}
