import SwiftUI
import TrainingDomain

struct SupersetEditor: View {
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    let day: RoutineDay
    let available: [ExercisePrescription]
    let defaultSets: Int
    let roundRest: TimeInterval
    let finalRest: TimeInterval
    let isWorkout: Bool
    var usualDay: RoutineDay?
    let save: (SupersetEdit, Bool) throws -> Void

    @State private var selected: Set<UUID> = []
    @State private var rounds = 1
    @State private var rest = SupersetRest()
    @State private var pending: SupersetEdit?
    @State private var failure: LocalizedStringKey?

    var body: some View {
        Form {
            let candidates = available.filter { $0.supersetID == nil }
            if candidates.count >= 2 {
                Section("Exercises of the day") {
                    ForEach(candidates) { exercise in
                        let included = selected.contains(exercise.id)
                        Button {
                            if included {
                                selected.remove(exercise.id)
                            } else {
                                if selected.isEmpty { rounds = exercise.sets ?? defaultSets }
                                selected.insert(exercise.id)
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: included ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(included ? Color.accentColor : .secondary)
                                    .accessibilityHidden(true)
                                RoutineExerciseSummary(exercise: exercise, sets: exercise.sets ?? defaultSets)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(included ? .isSelected : [])
                    }
                }
                if selected.count >= 2 {
                    Section {
                        Stepper(value: $rounds, in: 1...Int.max) {
                            LabeledContent("Rounds") { Text(rounds, format: .number).monospacedDigit() }
                        }
                        .accessibilityIdentifier("supersetRounds")
                        LabeledContent(
                            "Between rounds", value: formattedRest(rest.restBetweenRounds ?? roundRest, locale: locale))
                        LabeledContent(
                            "After superset", value: formattedRest(rest.restAfterSuperset ?? finalRest, locale: locale))
                        NavigationLink {
                            SupersetRestEditor(
                                settings: $rest, defaultRoundRest: roundRest, defaultFinalRest: finalRest)
                        } label: {
                            Label("Edit rests", systemImage: "timer").foregroundStyle(.tint)
                        }
                    } header: {
                        Text("Rounds and rests")
                    } footer: {
                        if candidates.contains(where: { selected.contains($0.id) && ($0.sets ?? defaultSets) != rounds }
                        ) {
                            Text("Each selected exercise will use the chosen number of rounds.")
                        }
                    }
                    Section {
                        Button {
                            submit(.create(id: UUID(), members: selected, rounds: rounds, rest: rest))
                        } label: {
                            Text("Create superset").fontWeight(.semibold).frame(maxWidth: .infinity, minHeight: 34)
                        }
                        .buttonStyle(.borderedProminent)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }
            }
            ForEach(groupIDs, id: \.self) { id in
                Section {
                    Button("Dissolve superset") { submit(.dissolve(id: id)) }
                } header: {
                    Text(verbatim: day.exercises.filter { $0.supersetID == id }.map(\.name).joined(separator: " + "))
                }
            }
        }
        .navigationTitle("Supersets")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Apply superset change",
            isPresented: Binding(
                get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending
        ) { edit in
            Button("This workout only") { commit(edit, usual: false) }
            if canSaveAsUsual(edit) {
                Button("Save as usual") { commit(edit, usual: true) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert(
            failure ?? "",
            isPresented: Binding(
                get: { failure != nil }, set: { if !$0 { failure = nil } })
        ) { Button("OK") {} }
    }

    private var groupIDs: [UUID] {
        var seen = Set<UUID>()
        return available.compactMap(\.supersetID).filter { seen.insert($0).inserted }
    }

    private func canSaveAsUsual(_ edit: SupersetEdit) -> Bool {
        guard var day = usualDay else { return false }
        return (try? day.apply(edit, defaultSets: defaultSets)) != nil
    }

    private func submit(_ edit: SupersetEdit) {
        if isWorkout { pending = edit } else { commit(edit, usual: true) }
    }

    private func commit(_ edit: SupersetEdit, usual: Bool) {
        do {
            try save(edit, usual)
            if !isWorkout { dismiss() }
        } catch SupersetError.incompatibleSetCounts {
            failure = "Choose enough rounds to include all completed sets."
        } catch {
            failure = "Could not update superset"
        }
    }
}
