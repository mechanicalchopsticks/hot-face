import SwiftUI
import TrainingAdapters
import TrainingDomain
import TrainingInterface
import TrainingRepositories

struct FinishedWorkoutView: View {
    @State var summary: WorkoutSummary
    let close: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @State private var failed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    header
                    ForEach(summary.exercises) { exercise in
                        SummaryExerciseCard(
                            exercise: exercise,
                            equipment: summary.snapshot.equipment.first { $0.id == exercise.prescription.equipmentID },
                            gymID: summary.snapshot.gymID
                        ) { rate(exercise.id, $0) }
                    }
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: scenePhase, initial: true) {
                guard scenePhase == .active else { return }
                do { try TrainingStorage.openStore().acknowledgeWorkoutSummary(id: summary.id) } catch { failed = true }
            }
            .navigationTitle("Workout summary")
            .toolbar { Button("Done", action: close) }
            .alert("Could not update workout", isPresented: $failed) { Button("OK") {} }
        }
    }

    private var header: some View {
        let recorded = summary.exercises.reduce(0) { $0 + $1.sets.count }
        let planned = summary.exercises.reduce(recorded) { $0 + $1.unperformed }
        return VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: summary.name).font(.largeTitle.bold())
            Text(summary.partial ? "Partially completed" : "Completed")
                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { metrics(recorded: recorded, planned: planned) }
                VStack(alignment: .leading, spacing: 6) { metrics(recorded: recorded, planned: planned) }
            }
            .font(.subheadline.weight(.medium)).foregroundStyle(.tint)
        }
        .padding(.bottom, 6)
    }

    @ViewBuilder private func metrics(recorded: Int, planned: Int) -> some View {
        if summary.duration >= 0 {
            Label {
                Text(verbatim: TrainingDisplayFormat.duration(seconds: Int(summary.duration), locale: locale))
            } icon: {
                Image(systemName: "clock")
            }
        }
        Label("\(recorded) of \(planned) sets", systemImage: "checkmark.circle")
    }

    private func rate(_ exerciseID: UUID, _ effort: Effort) {
        do {
            let store = try TrainingStorage.openStore()
            _ = try store.apply(
                SessionCommand(sessionID: summary.id, action: .rateFinished(exerciseID: exerciseID, effort: effort)),
                clock: SystemWorkoutClock())
            summary = try store.workoutSummary(id: summary.id)
        } catch { failed = true }
    }
}

struct SummarySetGroup {
    var first: Int
    var last: Int
    let performance: SetPerformance?

    static func groups(for exercise: WorkoutSummary.Exercise) -> [Self] {
        var groups: [Self] = []
        var previous = 0
        for set in exercise.sets {
            if set.number - 1 > previous {
                groups.append(Self(first: previous + 1, last: set.number - 1, performance: nil))
            }
            if set.number - 1 == previous, groups.last?.performance == set.performance {
                groups[groups.count - 1].last = set.number
            } else {
                groups.append(Self(first: set.number, last: set.number, performance: set.performance))
            }
            previous = set.number
        }
        if let planned = exercise.prescription.sets, planned > previous {
            groups.append(Self(first: previous + 1, last: planned, performance: nil))
        }
        return groups
    }

    var statusSymbol: String {
        guard let performance else { return "minus.circle" }
        return performance.isPartial ? "circle.lefthalf.filled" : "checkmark.circle"
    }

    var title: Text {
        if first == last { return Text("Set \(first)") }
        if last - first == 1 { return Text("Sets \(first) and \(last)") }
        return Text("Sets \(first)–\(last)")
    }
}

struct SummaryExerciseCard: View {
    let exercise: WorkoutSummary.Exercise
    let equipment: EquipmentDescription?
    let gymID: UUID
    var rate: ((Effort) -> Void)? = nil
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let groups = SummarySetGroup.groups(for: exercise)
        let load = exercise.sets.first?.performance.load
        let hasSharedLoad = load != nil && exercise.sets.allSatisfy { $0.performance.load == load }
        VStack(alignment: .leading, spacing: 12) {
            Label {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: exercise.prescription.name).font(.headline)
                    if let equipment {
                        EquipmentName(equipment: equipment, gymID: gymID).font(.subheadline).foregroundStyle(.secondary)
                    }
                    if hasSharedLoad, let load {
                        RecordedLoadDetails(load: load).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            } icon: {
                Image(
                    systemName: exercise.prescription.timedHolds != nil
                        ? "timer" : (load == nil ? "repeat" : "scalemass"))
            }
            .labelStyle(ExerciseEditorLabelStyle())

            if rate == nil {
                if let color = exercise.prescription.bandColor {
                    LabeledContent("Band color") { BandColorLabel(color: color) }
                }
                HistorySetComparison(exercise: exercise, groups: groups, showsLoads: !hasSharedLoad)
            } else {
                ForEach(groups.indices, id: \.self) { index in
                    let group = groups[index]
                    let partial = group.performance?.isPartial == true
                    let status: LocalizedStringKey =
                        group.performance == nil
                        ? (exercise.skipped ? "Skipped" : "Unperformed")
                        : (partial ? "Partially completed" : "Completed")
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: group.statusSymbol)
                            .foregroundStyle(group.performance == nil ? Color.secondary : Color.accentColor)
                            .accessibilityHidden(true)
                        let layout =
                            typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading))
                            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
                        layout {
                            group.title.foregroundStyle(.secondary)
                            if !typeSize.isAccessibilitySize { Spacer(minLength: 4) }
                            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4) {
                                if let performance = group.performance {
                                    if partial { Text("Partially completed").foregroundStyle(.secondary) }
                                    SummarySegments(performance: performance)
                                    if !hasSharedLoad, let load = performance.load { RecordedLoadDetails(load: load) }
                                } else {
                                    Text(status).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(group.performance != nil && !partial ? Text("Completed") : Text(""))
                }

            }

            if let effort = exercise.effort {
                Divider()
                LabeledContent("Effort") { Text(effort == .easy ? "Easy" : "Hard").fontWeight(.semibold) }
                    .font(.subheadline)
            } else if let rate, !exercise.sets.isEmpty {
                Divider()
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Text("Rate exercise")
                        Spacer()
                        ratingButtons(rate)
                    }
                    VStack(alignment: .leading) {
                        Text("Rate exercise")
                        ratingButtons(rate)
                    }
                }.font(.subheadline)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 19))
    }

    private func ratingButtons(_ rate: @escaping (Effort) -> Void) -> some View {
        HStack {
            Button("Easy") { rate(.easy) }
            Button("Hard") { rate(.hard) }
        }.buttonStyle(.bordered).buttonBorderShape(.capsule)
    }
}

struct SummarySegments: View {
    let performance: SetPerformance
    var showsIcons = true
    @Environment(\.locale) private var locale

    var body: some View {
        if performance.secondSideSegments != nil { Text("First side").foregroundStyle(.secondary) }
        segments(performance.segments)
        if let second = performance.secondSideSegments {
            Text("Second side").foregroundStyle(.secondary)
            segments(second)
        } else if performance.perSide {
            Text("Per side").foregroundStyle(.secondary)
        }
    }

    private func segments(_ values: [ExerciseSegment]) -> some View {
        ForEach(values.indices, id: \.self) { index in
            let segment = values[index]
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                switch segment {
                case .seconds(let seconds):
                    if showsIcons { Image(systemName: "timer").foregroundStyle(.tint).accessibilityHidden(true) }
                    Text(
                        verbatim: Duration.seconds(seconds).formatted(
                            .units(allowed: [.seconds], width: .abbreviated).locale(locale)))
                case .toFailure:
                    if showsIcons {
                        Image(systemName: "flag.checkered").foregroundStyle(.tint).accessibilityHidden(true)
                    }
                    Text("To failure · Reps unspecified")
                case .repetitions(let count):
                    if showsIcons { Image(systemName: "repeat").foregroundStyle(.tint).accessibilityHidden(true) }
                    Text("\(count) reps")
                }
            }.fontWeight(.semibold).monospacedDigit()
        }
    }
}
