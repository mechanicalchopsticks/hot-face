import SwiftUI
import TrainingDomain
import TrainingInterface

struct WorkoutReadyCards: View {
    let exercise: ExercisePrescription
    let equipment: EquipmentDescription?
    let gymID: UUID
    let number: Int
    let count: Int
    var nextSupersetMember = false

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var valueSize = 52

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    status
                    Spacer()
                    position
                }
                VStack(alignment: .leading, spacing: 4) {
                    status
                    position
                }
            }
            Text(verbatim: exercise.name)
                .font(.title2.bold())
                .accessibilityIdentifier("workoutSetName")
            Divider()
            ViewThatFits(in: .horizontal) {
                if !typeSize.isAccessibilitySize {
                    HStack(alignment: .top, spacing: 12) { metrics }
                }
                VStack(alignment: .leading, spacing: 16) { metrics }
            }
        }
        .padding(20)
        .background(cardColor, in: .rect(cornerRadius: 22))

        VStack(spacing: 12) {
            Group(subviews: details) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id { Divider() }
                    row
                }
            }
        }
        .font(.subheadline)
        .labelStyle(ExerciseEditorLabelStyle())
        .padding(18)
        .background(cardColor, in: .rect(cornerRadius: 18))
    }

    private var status: some View {
        let title: LocalizedStringKey = nextSupersetMember ? "Next superset member" : "Set ready"
        return Label(title, systemImage: "checkmark.circle").font(.subheadline.weight(.semibold))
    }

    private var position: some View {
        Text("Set \(number) of \(count)").font(.subheadline).foregroundStyle(.secondary)
    }

    private var cardColor: Color { Color(uiColor: .secondarySystemGroupedBackground) }

    @ViewBuilder
    private var metrics: some View {
        metric(Label("Load", systemImage: "scalemass")) {
            if let load = exercise.load.value {
                Text(verbatim: TrainingDisplayFormat.load(load, locale: locale))
            } else {
                Text("Undefined")
            }
        } note: {
            if let load = exercise.load.value {
                VStack(alignment: .leading, spacing: 4) {
                    Text(load.representation.title)
                    if case .estimated = exercise.load { Text("Estimated load") }
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        metric(prescriptionLabel) {
            if prescriptionIsMixed {
                Text(
                    verbatim: exercise.segments.map { workoutSegmentLabel($0, locale: locale) }.joined(separator: " + ")
                )
            } else {
                Text(verbatim: TrainingDisplayFormat.segments(exercise.segments, locale: locale))
            }
        } note: {
            if exercise.perSide { Text("Per side").font(.footnote).foregroundStyle(.secondary) }
        }
    }

    private var prescriptionIsMixed: Bool {
        exercise.timedHolds == nil
            && exercise.segments.contains { segment in
                if case .seconds = segment { return true }
                return false
            }
    }

    private var prescriptionLabel: Label<Text, Image> {
        if exercise.timedHolds != nil { return Label("Duration", systemImage: "timer") }
        if prescriptionIsMixed { return Label("Prescription", systemImage: "list.number") }
        return Label("Repetitions", systemImage: "repeat")
    }

    private func metric(
        _ label: Label<Text, Image>, @ViewBuilder value: () -> some View,
        @ViewBuilder note: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            label.labelStyle(ExerciseEditorLabelStyle()).font(.subheadline).foregroundStyle(.secondary)
            value()
                .font(.system(size: valueSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
            note()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var details: some View {
        if let variant = exercise.variant {
            LabeledContent {
                Text(verbatim: variant)
            } label: {
                Label("Variant", systemImage: "slider.horizontal.3")
            }
        }
        WorkoutEquipmentDetails(exercise: exercise, equipment: equipment, gymID: gymID)
    }
}

#if targetEnvironment(simulator)
    #Preview("Serie lista") {
        let equipment = EquipmentDescription(name: "Barra", kind: .barbell, unit: .kg)
        let exercise: ExercisePrescription = {
            var prescription = ExercisePrescription(name: "Peso muerto rumano", sets: 3, segments: [.repetitions(10)])
            prescription.load = .confirmed(
                ExerciseLoad(amount: 40, unit: .kg, representation: .includingEquipment, implementCount: 1))
            prescription.station = "Rack 2"
            prescription.instructions = "Acercá la barra al cuerpo."
            return prescription
        }()
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                WorkoutReadyCards(exercise: exercise, equipment: equipment, gymID: UUID(), number: 2, count: 3)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .environment(\.locale, Locale(identifier: "es"))
    }
#endif
