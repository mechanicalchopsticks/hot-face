import CoreTransferable
import SwiftUI
import TrainingApplication
import TrainingDomain
import TrainingInterface
import UniformTypeIdentifiers

struct HistoryView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @Environment(\.dynamicTypeSize) private var typeSize
    let operations: HistoryOperations
    let notes: NoteOperations
    @State private var snapshot: HistorySnapshot?
    @State private var failed = false
    @State private var exportFiles: [ExportedCSV] = []
    @State private var exporting = false
    @State private var exportFailed = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if failed {
                        Button("Could not load history. Try again", action: reload)
                    } else if let snapshot {
                        let history = snapshot.history
                        let changes = snapshot.changes
                        let layout =
                            typeSize.isAccessibilitySize
                            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                            : AnyLayout(HStackLayout(spacing: 6))
                        layout {
                            if !history.sessions.isEmpty {
                                NavigationLink {
                                    ProgressViewList(groups: history.progress)
                                } label: {
                                    shortcut("Progress", symbol: "chart.xyaxis.line")
                                }
                                .accessibilityLabel("Progress and records")
                            }
                            NavigationLink {
                                HistoryNotesView(
                                    operations: notes,
                                    scope: .history(
                                        Dictionary(uniqueKeysWithValues: history.sessions.map { ($0.id, $0.name) })))
                            } label: {
                                shortcut("Notes", symbol: "note.text")
                            }
                            if !changes.isEmpty {
                                NavigationLink {
                                    PrescriptionChangesView(changes: changes)
                                } label: {
                                    shortcut("Changes", symbol: "list.bullet.rectangle")
                                }.accessibilityLabel("Usual prescription changes")
                            }
                        }.padding(.bottom, 4)
                        if history.sessions.isEmpty {
                            ContentUnavailableView(
                                "No workouts yet", systemImage: "clock",
                                description: Text("Your finished workouts will appear here."))
                        } else {
                            sessionDays(history.sessions)
                        }
                    }
                }.padding(.horizontal, 16).padding(.vertical, 10)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("History")
            .toolbar {
                Button("Export CSV", systemImage: "square.and.arrow.up") {
                    do {
                        exportFiles = try operations.exportCSV().map(ExportedCSV.init)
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

    private func shortcut(_ title: LocalizedStringKey, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 6).frame(maxWidth: .infinity, minHeight: 44)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
    }

    private func sessionDays(_ sessions: [WorkoutSummary]) -> some View {
        var localCalendar = calendar
        localCalendar.timeZone = timeZone
        let days = Dictionary(grouping: sessions) { localCalendar.startOfDay(for: $0.finishedAt) }
        let dateFormat = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide)
        return ForEach(days.sorted { $0.key > $1.key }, id: \.key) { day, sessions in
            let currentYear = localCalendar.isDate(day, equalTo: .now, toGranularity: .year)
            Text(day, format: currentYear ? dateFormat : dateFormat.year())
                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                .padding(.leading, 3).padding(.top, 6)
                .accessibilityAddTraits(.isHeader).accessibilityIdentifier("historyDay")
            ForEach(sessions) { session in
                NavigationLink {
                    HistorySessionDetail(session: session, notes: notes)
                } label: {
                    HistorySessionCard(session: session)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("historySession")
            }
        }
    }

    private func reload() {
        do {
            snapshot = try operations.load()
            failed = false
        } catch { failed = true }
    }
}

private struct HistorySessionCard: View {
    let session: WorkoutSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(verbatim: session.name).font(.title3.bold())
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary).accessibilityHidden(true)
            }
            Text(verbatim: "\(session.snapshot.routineName) · \(session.snapshot.gymName)")
                .font(.subheadline).foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack {
                    status
                    Spacer(minLength: 8)
                    HistoryDuration(duration: session.duration)
                }
                VStack(alignment: .leading) {
                    status
                    HistoryDuration(duration: session.duration)
                }
            }.font(.subheadline.weight(.semibold)).padding(.top, 4)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 17))
        .accessibilityElement(children: .combine)
    }

    private var status: some View {
        Label(
            session.partial ? "Partial" : "Completed",
            systemImage: session.partial ? "circle.lefthalf.filled" : "checkmark.circle"
        )
        .font(.footnote.weight(.medium))
        .foregroundStyle(session.partial ? Color.accentColor : .secondary)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(
            session.partial ? Color.accentColor.opacity(0.10) : Color(uiColor: .systemGroupedBackground), in: Capsule())
    }
}

private struct HistoryDuration: View {
    @Environment(\.locale) private var locale
    let duration: TimeInterval

    var body: some View {
        if duration >= 0 {
            let elapsed = Duration.seconds(Int(duration)).formatted(.time(pattern: .hourMinuteSecond).locale(locale))
            Label {
                Text(verbatim: elapsed).monospacedDigit()
            } icon: {
                Image(systemName: "clock")
            }
        } else {
            Text("Duration unknown")
        }
    }
}

private struct SessionHeading: View {
    let session: WorkoutSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(session.finishedAt, style: .date).font(.caption).foregroundStyle(.secondary)
            Text(verbatim: session.name).font(.largeTitle.bold())
            Text(verbatim: "\(session.snapshot.routineName) · \(session.snapshot.gymName)")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { metrics }
                VStack(alignment: .leading, spacing: 4) { metrics }
            }
            .font(.subheadline).foregroundStyle(.tint)
        }
    }

    @ViewBuilder private var metrics: some View {
        Text(session.partial ? "Partially completed" : "Completed")
        HistoryDuration(duration: session.duration)
        let recorded = session.exercises.reduce(0) { $0 + $1.sets.count }
        let planned = session.exercises.reduce(recorded) { $0 + $1.unperformed }
        Label("\(recorded) of \(planned) sets", systemImage: "checkmark.circle")
    }
}

private struct HistorySessionDetail: View {
    let session: WorkoutSummary
    let notes: NoteOperations

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                SessionHeading(session: session)
                NavigationLink {
                    HistoryNotesView(operations: notes, scope: .session(session))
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
            if let load = exercise.prescription.load.value {
                RecordedLoadDetails(load: load)
                if case .estimated = exercise.prescription.load { Text("Estimated load").font(.caption) }
            }
        }.foregroundStyle(.secondary)
    }

    private func result(_ group: SummarySetGroup) -> some View {
        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4) {
            if let performance = group.performance {
                SummarySegments(performance: performance, showsIcons: false)
                if let load = performance.load { RecordedLoadDetails(load: load) }
            } else {
                Text(exercise.skipped ? "Skipped" : "Unperformed").foregroundStyle(.secondary)
            }
        }
    }
}

struct EquipmentName: View {
    let equipment: EquipmentDescription
    let gymID: UUID
    var text: Text {
        equipment.isGeneric(in: gymID) ? Text(equipment.kind.title) : Text(verbatim: equipment.name)
    }
    var body: some View { text }
}

private struct ProgressViewList: View {
    let groups: [ExerciseProgress]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(groups) { group in
                    NavigationLink {
                        ExerciseProgressDetail(group: group)
                    } label: {
                        ExerciseProgressCard(group: group)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("exerciseProgressCard")
                }
            }.padding(.horizontal, 16).padding(.vertical, 10)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Progress and records")
    }
}

private struct ExerciseProgressCard: View {
    let group: ExerciseProgress
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: group.id.name).font(.title3.bold())
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary).accessibilityHidden(true)
            }
            ProgressContext(group: group)
                .font(.subheadline).foregroundStyle(.secondary)
            featuredRecord.padding(.top, 4)
        }
        .padding(.horizontal, 15).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 17))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var featuredRecord: some View {
        if let load = group.heaviestLoad {
            record(
                "Heaviest load", symbol: "scalemass", value: load.amount.formatted(.number.locale(locale)),
                unit: Text(verbatim: load.unit.rawValue))
        } else if let seconds = group.longestHold {
            record(
                "Longest hold", symbol: "timer", value: seconds.formatted(.number.locale(locale)),
                unit: Text(verbatim: UnitDuration.seconds.symbol))
        } else if let reps = group.mostRepetitions {
            record(
                "Most repetitions", symbol: "repeat", value: reps.formatted(.number.locale(locale)), unit: Text("reps"))
        } else {
            Text("No measured record").font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func record(_ title: LocalizedStringKey, symbol: String, value: String, unit: Text) -> some View {
        let label = Label {
            Text(title).foregroundStyle(.secondary)
        } icon: {
            Image(systemName: symbol).foregroundStyle(.tint)
        }.font(.subheadline.weight(.medium))
        let amount = HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(verbatim: value).font(.title.bold()).monospacedDigit()
            unit.font(.subheadline.weight(.semibold))
        }.foregroundStyle(.tint)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                label
                Spacer(minLength: 8)
                amount
            }
            VStack(alignment: .leading, spacing: 4) {
                label
                amount
            }
        }
    }
}

private struct ProgressContext: View {
    let group: ExerciseProgress
    @Environment(\.locale) private var locale
    var body: some View {
        let id = group.id
        let gym = Text(verbatim: group.gymName)
        let parts: [Text] = [
            group.equipment.map { EquipmentName(equipment: $0, gymID: id.gymID).text },
            id.variant.map { Text(verbatim: $0) },
            id.station.map { Text(verbatim: $0) },
            id.representation.map { Text($0.title) },
            id.perSide ? Text("Per side") : nil,
        ].compactMap { $0 }
        parts.reduce(gym) { Text("\($0) · \($1)") }
        if let band = id.bandColor { BandColorLabel(color: band) }
        if let count = id.implementCount, count > 1 {
            LabeledContent("Dumbbells used", value: count.formatted(.number.locale(locale)))
        }
    }
}

private struct ExerciseProgressDetail: View {
    let group: ExerciseProgress
    @Environment(\.locale) private var locale
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        var localCalendar = calendar
        localCalendar.timeZone = timeZone
        let days = group.days(in: localCalendar)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                ProgressContext(group: group).font(.subheadline).foregroundStyle(.secondary)
                Text("Personal records").font(.headline).padding(.top, 8)
                records
                Text("Performed sets").font(.headline).padding(.top, 8)
                ForEach(days) { day in
                    VStack(alignment: .leading, spacing: 8) {
                        let dateFormat = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide)
                        let currentYear = localCalendar.isDate(day.date, equalTo: .now, toGranularity: .year)
                        Text(day.date, format: currentYear ? dateFormat : dateFormat.year())
                            .font(.headline).accessibilityAddTraits(.isHeader)
                        ForEach(day.exercises) { exercise in
                            if day.exercises.count > 1 {
                                Text(exercise.startedAt, style: .time).font(.caption).foregroundStyle(.secondary)
                            }
                            ForEach(exercise.runs) { run in
                                if run.id != exercise.runs.first?.id { Divider() }
                                runRow(run, isOnlyRun: exercise.runs.count == 1)
                            }
                        }
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 17))
                }
            }.padding(.horizontal, 16).padding(.vertical, 10)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(Text(verbatim: group.id.name))
    }

    @ViewBuilder private var records: some View {
        let load = group.heaviestLoad
        let reps = group.mostRepetitions
        let hold = group.longestHold
        if load == nil && reps == nil && hold == nil {
            Text("No measured record").font(.subheadline).foregroundStyle(.secondary)
        } else {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: typeSize.isAccessibilitySize ? 260 : 145), spacing: 8)],
                spacing: 8
            ) {
                if let load {
                    tile(
                        "Heaviest load", "scalemass", value: load.amount.formatted(.number.locale(locale)),
                        unit: Text(verbatim: load.unit.rawValue))
                }
                if let reps {
                    tile(
                        "Most repetitions", "repeat", value: reps.formatted(.number.locale(locale)), unit: Text("reps"))
                }
                if let hold {
                    tile(
                        "Longest hold", "timer", value: hold.formatted(.number.locale(locale)),
                        unit: Text(verbatim: UnitDuration.seconds.symbol))
                }
            }
        }
    }

    private func tile(_ title: LocalizedStringKey, _ symbol: String, value: String, unit: Text) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: symbol).font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(verbatim: value).font(.largeTitle.bold()).monospacedDigit()
                unit.font(.subheadline.weight(.semibold))
            }.foregroundStyle(.tint)
        }.padding(13).frame(maxWidth: .infinity, alignment: .leading)
            .background(.tint.opacity(0.08), in: .rect(cornerRadius: 14))
            .accessibilityElement(children: .combine)
    }

    private func runRow(_ run: ExerciseProgress.SetRun, isOnlyRun: Bool) -> some View {
        let first = run.first
        let label: Text
        if first.number == run.lastNumber {
            label = Text("Set \(first.number)")
        } else if isOnlyRun && first.number == 1 {
            label = Text("\(run.lastNumber) sets")
        } else {
            label = Text("Sets \(first.number)–\(run.lastNumber)")
        }
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 10))
        return layout {
            Label {
                label.foregroundStyle(.secondary)
            } icon: {
                Image(systemName: first.performance.isPartial ? "circle.lefthalf.filled" : "checkmark.circle")
                    .foregroundStyle(.tint)
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 3) }
            if let load = first.performance.load {
                Text(verbatim: TrainingDisplayFormat.load(load, locale: locale)).fontWeight(.semibold)
            }
            VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 3) {
                SummarySegments(performance: first.performance, showsIcons: false)
            }
        }.font(.subheadline).padding(.vertical, 3)
            .accessibilityElement(children: .combine)
            .accessibilityValue(first.performance.isPartial ? Text("Partially completed") : Text("Completed"))
            .accessibilityIdentifier("progressSetRun")
    }
}

private struct ExportedCSV: Transferable {
    let file: HistoryCSVFile

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { item in item.file.data }
            .suggestedFileName { $0.file.name }
    }
}
