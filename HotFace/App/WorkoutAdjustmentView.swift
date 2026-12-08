import SwiftUI
import TrainingApplication
import TrainingDomain
import TrainingInterface
import TrainingRepositories

struct WorkoutAdjustmentView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State var exercise: ExercisePrescription
    let workout: OpenWorkout
    let save: (SessionCommand.Action) throws -> Void
    @State private var canSaveAsUsual = false
    @State private var previous: ExercisePrescription?
    @State private var gym: GymProfile?
    @State private var usual = false
    @State private var failed = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    switch singleSegment {
                    case .repetitions(let reps):
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 8) {
                                setCount
                                repetitions(reps, at: 0)
                            }
                            VStack(spacing: 8) {
                                setCount
                                repetitions(reps, at: 0)
                            }
                        }
                    case .seconds(let count):
                        setCount
                        durationPicker(count, at: 0)
                            .padding(14)
                            .background(.background, in: .rect(cornerRadius: 16))
                    case .toFailure:
                        setCount
                        Label {
                            Text(TrainingDisplayFormat.toFailure(locale: locale))
                        } icon: {
                            Image(systemName: "flag.checkered")
                        }
                        .padding(14)
                    case nil:
                        setCount
                    }
                } header: {
                    VStack(alignment: .leading, spacing: 5) {
                        if let group = exercise.group {
                            Text(verbatim: group).font(.subheadline.weight(.semibold)).foregroundStyle(.tint)
                        }
                        Text(verbatim: exercise.name).font(.largeTitle.bold())
                    }
                    .textCase(nil)
                    .foregroundStyle(.primary)
                    .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 10, trailing: 0))
                }
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)

                if exercise.segments.count > 1 {
                    Section {
                        ForEach(exercise.segments.indices, id: \.self) { index in
                            groupedSegment(at: index)
                        }
                    } header: {
                        Label("Segments in each set", systemImage: "repeat")
                    }
                }

                if let gym, let equipment = gym.equipment(withID: exercise.equipmentID) {
                    Section {
                        NavigationLink {
                            ExerciseLoadEditor(
                                exerciseName: exercise.name, load: $exercise.load, gym: gym, equipment: equipment)
                        } label: {
                            LabeledContent {
                                if let load = exercise.load.value {
                                    Text(verbatim: TrainingDisplayFormat.load(load, locale: locale))
                                } else {
                                    Text("Undefined")
                                }
                            } label: {
                                Label("Load", systemImage: "scalemass").labelStyle(ExerciseEditorLabelStyle())
                            }
                        }
                    }
                }
                if let previous {
                    Section {
                        Button("Reuse previous adjustment", systemImage: "arrow.counterclockwise") {
                            exercise.sets = previous.sets
                            exercise.segments = previous.segments
                            exercise.load = previous.load
                        }
                    }
                }
                if canSaveAsUsual {
                    Section {
                        Toggle("Save as usual", isOn: $usual)
                    } footer: {
                        if !usual { Text("This workout only") }
                    }
                }
            }
            .listSectionSpacing(14)
            .presentationDragIndicator(.visible)
            .navigationTitle("Adjust exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try save(
                                .adjust(
                                    exerciseID: exercise.id, sets: exercise.sets ?? 1, segments: exercise.segments,
                                    load: exercise.load, saveAsUsual: usual))
                            dismiss()
                        } catch { failed = true }
                    }
                }
            }
            .task {
                do {
                    let store = try TrainingStorage.openStore()
                    gym = try store.gymCatalog().gyms.first { $0.id == workout.prescription.gymID }
                    let routine = try store.routine(id: workout.prescription.routineID)
                    canSaveAsUsual =
                        routine?.plan.days.first { $0.id == workout.prescription.day.id }?.exercises.contains {
                            $0.id == exercise.id
                        } == true
                    previous = try store.previousAdjustment(for: exercise.id, in: workout.prescription.routineID)
                } catch { failed = true }
            }
            .alert("Could not update workout", isPresented: $failed) { Button("OK") {} }
        }
    }

    private var singleSegment: ExerciseSegment? {
        exercise.segments.count == 1 ? exercise.segments.first : nil
    }

    @ViewBuilder private func groupedSegment(at index: Int) -> some View {
        switch exercise.segments[index] {
        case .repetitions(let count):
            Stepper(
                value: Binding(get: { count }, set: { exercise.segments[index] = .repetitions($0) }),
                in: 1...Int.max
            ) {
                HStack {
                    segmentLabel(Text("Repetitions"), symbol: "repeat", index: index)
                    Spacer()
                    Text(count, format: .number).font(.title3.weight(.semibold)).monospacedDigit()
                }
            }
        case .seconds(let count):
            DisclosureGroup {
                durationPicker(count, at: index)
            } label: {
                HStack {
                    segmentLabel(Text("Timed hold"), symbol: "timer", index: index)
                    Spacer()
                    Text(verbatim: TrainingDisplayFormat.duration(seconds: count, locale: locale))
                        .font(.title3.weight(.semibold)).monospacedDigit()
                }
            }
        case .toFailure:
            segmentLabel(Text(TrainingDisplayFormat.toFailure(locale: locale)), symbol: "flag.checkered", index: index)
        }
    }

    private func segmentLabel(_ title: Text, symbol: String, index: Int) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 3) {
                Text("Segment \(index + 1)").font(.caption).foregroundStyle(.secondary)
                title.font(.body.weight(.medium))
            }
        } icon: {
            Image(systemName: symbol)
        }
        .labelStyle(ExerciseEditorLabelStyle())
        .padding(.vertical, 4)
    }

    private func durationPicker(_ count: Int, at index: Int) -> some View {
        DurationPicker(
            "Duration",
            seconds: Binding(get: { count }, set: { exercise.segments[index] = .seconds($0) }),
            range: 1...3600)
    }

    private var setCount: some View {
        AdjustmentCountTile(
            title: "Sets",
            value: Binding(get: { exercise.sets ?? 1 }, set: { exercise.sets = $0 }))
    }

    private func repetitions(_ count: Int, at index: Int) -> some View {
        AdjustmentCountTile(
            title: "Repetitions",
            value: Binding(get: { count }, set: { exercise.segments[index] = .repetitions($0) }))
    }
}

private struct AdjustmentCountTile: View {
    let title: LocalizedStringKey
    @Binding var value: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.subheadline.weight(.semibold))
            HStack(spacing: 2) {
                changeButton("Decrease", symbol: "minus", disabled: value <= 1) { value -= 1 }
                Spacer(minLength: 0)
                Text(value, format: .number)
                    .font(.largeTitle.bold()).fontDesign(.rounded).monospacedDigit()
                    .minimumScaleFactor(0.5).lineLimit(1)
                Spacer(minLength: 0)
                changeButton("Increase", symbol: "plus", disabled: value == Int.max) { value += 1 }
            }
            .foregroundStyle(.tint)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.tint.opacity(0.10), in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .contain)
    }

    private func changeButton(
        _ label: LocalizedStringKey, symbol: String, disabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.subheadline.bold())
                .frame(width: 30, height: 30).background(.background, in: .circle)
                .frame(minWidth: 44, minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
        .accessibilityValue(Text(title))
        .disabled(disabled)
    }
}
