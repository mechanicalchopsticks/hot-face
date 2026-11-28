import CoreTransferable
import SwiftUI
import TrainingDomain
import TrainingInterface
import TrainingRepositories
import UniformTypeIdentifiers

struct HistoryView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var history: WorkoutHistory?
    @State private var changes: [PrescriptionHistoryEntry] = []
    @State private var failed = false
    @State private var exportFiles: [ExportedCSV] = []
    @State private var exporting = false
    @State private var exportFailed = false

    var body: some View {
        NavigationStack {
            List {
                if failed {
                    Button("Could not load history. Try again", action: reload)
                } else if let history {
                    NavigationLink("Notes") { HistoryNotesView(sessionID: nil) }
                    if !changes.isEmpty {
                        NavigationLink("Usual prescription changes") { PrescriptionChangesView(changes: changes) }
                    }
                    if history.sessions.isEmpty {
                        ContentUnavailableView(
                            "No workouts yet", systemImage: "clock",
                            description: Text("Your finished workouts will appear here."))
                    } else {
                        NavigationLink("Progress and records") { ProgressViewList(groups: history.progress) }
                        ForEach(history.sessions) { session in
                            NavigationLink {
                                HistorySessionDetail(session: session)
                            } label: {
                                SessionHeading(session: session)
                            }
                            .accessibilityIdentifier("historySession")
                        }
                    }
                }
            }
            .navigationTitle("History")
            .toolbar {
                Button("Export CSV", systemImage: "square.and.arrow.up") {
                    do {
                        exportFiles = try TrainingStorage.openStore().exportHistoryCSV().map(ExportedCSV.init)
                        exporting = true
                    } catch { exportFailed = true }
                }.accessibilityIdentifier("exportHistoryCSV")
            }
            .fileExporter(isPresented: $exporting, items: exportFiles, contentTypes: [.commaSeparatedText]) { result in
                if case .failure = result { exportFailed = true }
                exportFiles = []
            } onCancellation: {
                exportFiles = []
            }
            .alert("Could not export history", isPresented: $exportFailed) { Button("OK") {} }
            .onAppear(perform: reload)
            .onChange(of: scenePhase) { if scenePhase == .active { reload() } }
        }
    }

    private func reload() {
        do {
            let store = try TrainingStorage.openStore()
            history = try store.workoutHistory()
            changes = try store.prescriptionChanges()
            failed = false
        } catch { failed = true }
    }
}

private struct SessionHeading: View {
    @Environment(\.locale) private var locale
    let session: WorkoutSummary
    var detailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: detailed ? 6 : 4) {
            Text(session.finishedAt, style: .date).font(.caption).foregroundStyle(.secondary)
            Text(verbatim: session.name).font(detailed ? .largeTitle.bold() : .headline)
            Text(verbatim: "\(session.snapshot.routineName) · \(session.snapshot.gymName)")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { metrics }
                VStack(alignment: .leading, spacing: 4) { metrics }
            }
            .font(.subheadline)
            .foregroundStyle(detailed ? Color.accentColor : Color.secondary)
        }
    }

    @ViewBuilder private var metrics: some View {
        Text(session.partial ? "Partially completed" : "Completed")
        if session.duration >= 0 {
            let elapsed = Duration.seconds(Int(session.duration)).formatted(
                .time(pattern: .hourMinuteSecond).locale(locale))
            Label {
                Text(verbatim: elapsed).monospacedDigit()
            } icon: {
                Image(systemName: "clock")
            }
        } else {
            Text("Duration unknown")
        }
        if detailed {
            let recorded = session.exercises.reduce(0) { $0 + $1.sets.count }
            let planned = session.exercises.reduce(recorded) { $0 + $1.unperformed }
            Label("\(recorded) of \(planned) sets", systemImage: "checkmark.circle")
        }
    }
}

private struct HistorySessionDetail: View {
    let session: WorkoutSummary

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                SessionHeading(session: session, detailed: true)
                NavigationLink {
                    HistoryNotesView(sessionID: session.id)
                } label: {
                    HStack {
                        Label("Session notes", systemImage: "note.text")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                    }
                    .padding()
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 14))
                }
                ForEach(session.exercises) { exercise in
                    SummaryExerciseCard(
                        exercise: exercise,
                        equipment: session.snapshot.equipment.first { $0.id == exercise.prescription.equipmentID },
                        gymID: session.snapshot.gymID)
                }
            }.padding()
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Workout details").navigationBarTitleDisplayMode(.inline)
    }
}

struct HistorySetComparison: View {
    let exercise: WorkoutSummary.Exercise
    let groups: [SummarySetGroup]
    let showsLoads: Bool
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            ForEach(groups.indices, id: \.self) { index in
                let group = groups[index]
                VStack(alignment: .leading, spacing: 6) {
                    position(group)
                    Text("Planned").font(.caption)
                    target
                    Text("Recorded").font(.caption)
                    result(group)
                }
            }
        } else {
            Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    Text("Sets").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Planned")
                    Text("Recorded")
                }.font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Divider().gridCellUnsizedAxes(.horizontal)
                ForEach(groups.indices, id: \.self) { index in
                    let group = groups[index]
                    GridRow(alignment: .firstTextBaseline) {
                        position(group).gridColumnAlignment(.leading)
                        target.accessibilityHint("Planned")
                        result(group).accessibilityHint("Recorded")
                    }
                }
            }.font(.subheadline)
        }
    }

    private func position(_ group: SummarySetGroup) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: group.statusSymbol)
                .foregroundStyle(group.performance == nil ? Color.secondary : Color.accentColor)
                .accessibilityHidden(true)
            group.title
        }.accessibilityElement(children: .combine)
            .accessibilityValue(
                group.performance.map { $0.isPartial ? Text("Partially completed") : Text("Completed") }
                    ?? Text(exercise.skipped ? "Skipped" : "Unperformed"))
    }

    private var target: some View {
        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing) {
            ForEach(exercise.prescription.segments.indices, id: \.self) { index in
                let segment = exercise.prescription.segments[index]
                if case .seconds(let seconds) = segment {
                    Text(
                        verbatim: Duration.seconds(seconds).formatted(
                            .units(allowed: [.seconds], width: .abbreviated).locale(locale)))
                } else {
                    Text(verbatim: workoutSegmentLabel(segment, locale: locale))
                }
            }
            if exercise.prescription.perSide { Text("Per side").font(.caption) }
        }.foregroundStyle(.secondary)
    }

    private func result(_ group: SummarySetGroup) -> some View {
        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4) {
            if let performance = group.performance {
                SummarySegments(performance: performance, showsIcons: false)
                if showsLoads, let load = performance.load { RecordedLoadDetails(load: load) }
            } else {
                Text(exercise.skipped ? "Skipped" : "Unperformed").foregroundStyle(.secondary)
            }
        }
    }
}

struct EquipmentName: View {
    let equipment: EquipmentDescription
    let gymID: UUID
    var body: some View {
        if equipment.isGeneric(in: gymID) { Text(equipment.kind.title) } else { Text(verbatim: equipment.name) }
    }
}

private struct ProgressViewList: View {
    let groups: [ExerciseProgress]
    @Environment(\.locale) private var locale
    var body: some View {
        List(groups) { group in
            NavigationLink {
                List {
                    Section("Personal records") {
                        if let load = group.heaviestLoad {
                            LabeledContent("Heaviest load", value: TrainingDisplayFormat.load(load, locale: locale))
                        }
                        if let reps = group.mostRepetitions {
                            LabeledContent("Most repetitions", value: reps.formatted())
                        }
                        if let seconds = group.longestHold {
                            LabeledContent(
                                "Longest hold", value: TrainingDisplayFormat.duration(seconds: seconds, locale: locale))
                        }
                        if group.heaviestLoad == nil && group.mostRepetitions == nil && group.longestHold == nil {
                            Text("No measured record")
                        }
                    }
                    Section("Performed sets") {
                        ForEach(group.sets) { set in
                            VStack(alignment: .leading) {
                                Text(set.performedAt, style: .date).font(.caption)
                                RecordedSetView(set: set)
                            }
                        }
                    }
                }.navigationTitle(Text(verbatim: group.id.name))
            } label: {
                VStack(alignment: .leading) {
                    Text(verbatim: group.id.name).font(.headline)
                    Text(verbatim: group.gymName)
                    if let item = group.equipment { EquipmentName(equipment: item, gymID: group.id.gymID) }
                    if let variant = group.id.variant { Text(verbatim: variant) }
                    if let station = group.id.station { Text(verbatim: station) }
                    if let band = group.id.bandColor { BandColorLabel(color: band) }
                    if group.id.perSide { Text("Per side") }
                    if let unit = group.id.unit, let representation = group.id.representation {
                        HStack {
                            Text(verbatim: unit.rawValue)
                            Text(representation.title)
                        }
                        if let count = group.id.implementCount, count > 1 {
                            LabeledContent("Dumbbells used", value: count.formatted())
                        }
                    }
                }
            }
        }.navigationTitle("Progress and records")
    }
}

private struct ExportedCSV: Transferable {
    let file: HistoryCSVFile

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { item in item.file.data }
            .suggestedFileName { $0.file.name }
    }
}
