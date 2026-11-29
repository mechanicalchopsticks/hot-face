import SwiftUI
import TrainingDomain
import TrainingInterface
import TrainingRepositories

struct PrescriptionChangesView: View {
    let changes: [PrescriptionHistoryEntry]
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone

    var body: some View {
        var localCalendar = calendar
        localCalendar.timeZone = timeZone
        let days = Dictionary(grouping: changes) { localCalendar.startOfDay(for: $0.date) }
        let format = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide)
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                Text("Usual prescription changes").font(.largeTitle.bold())
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                ForEach(days.sorted { $0.key > $1.key }, id: \.key) { day, entries in
                    let currentYear = localCalendar.isDate(day, equalTo: .now, toGranularity: .year)
                    Text(day, format: currentYear ? format : format.year())
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                        .padding(.leading, 2).padding(.top, 7).accessibilityAddTraits(.isHeader)
                    ForEach(entries) { change in PrescriptionChangeCard(change: change) }
                }
            }.padding(.horizontal, 16).padding(.vertical, 10)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct PrescriptionChangeCard: View {
    let change: PrescriptionHistoryEntry
    @State private var showsDetails = false
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let old = change.previous, let new = change.updated {
                Button {
                    showsDetails.toggle()
                } label: {
                    HStack {
                        Text(verbatim: new.name).font(.headline)
                        Spacer()
                        Image(systemName: showsDetails ? "chevron.up" : "chevron.down")
                            .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    }.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Prescription details")
                .accessibilityValue(Text(verbatim: new.name))
                .accessibilityAddTraits(showsDetails ? .isSelected : [])
                if old.id != new.id || old.name != new.name {
                    difference(
                        "Exercise name", "arrow.triangle.2.circlepath", Text(verbatim: old.name),
                        Text(verbatim: new.name))
                }
                if old.load.value?.amount != new.load.value?.amount || old.load.value?.unit != new.load.value?.unit {
                    difference("Weight", "scalemass", weight(old.load), weight(new.load))
                }
                if old.sets != new.sets {
                    difference("Sets", "square.stack", setCount(old.sets), setCount(new.sets))
                }
                if old.segments != new.segments {
                    if case .repetitions(let before)? = old.segments.first, old.segments.count == 1,
                        case .repetitions(let after)? = new.segments.first, new.segments.count == 1
                    {
                        difference("Repetitions", "repeat", Text(before, format: .number), Text(after, format: .number))
                    } else {
                        difference(
                            "Segments in each set", "timer", Text(verbatim: segments(old)),
                            Text(verbatim: segments(new)))
                    }
                }
                if old.equipmentID != new.equipmentID {
                    difference(
                        "Equipment", "dumbbell", equipment(change.previousEquipment), equipment(change.updatedEquipment)
                    )
                }
                if old.variant != new.variant {
                    difference("Variant", "slider.horizontal.3", optionalText(old.variant), optionalText(new.variant))
                }
                if old.station != new.station {
                    difference("Station", "mappin", optionalText(old.station), optionalText(new.station))
                }
                if old.bandColor != new.bandColor {
                    difference(
                        "Band color", "swatchpalette", BandColorLabel(color: old.bandColor),
                        BandColorLabel(color: new.bandColor))
                }
                if old.perSide != new.perSide {
                    difference(
                        "Per side", "arrow.left.and.right", Text(old.perSide ? "Yes" : "No"),
                        Text(new.perSide ? "Yes" : "No"))
                }
                if let before = old.load.value, let after = new.load.value {
                    if before.representation != after.representation {
                        difference(
                            "Load representation", "scalemass", Text(before.representation.title),
                            Text(after.representation.title))
                    }
                    if before.implementCount != after.implementCount {
                        difference(
                            "Dumbbells used", "dumbbell", Text(before.implementCount, format: .number),
                            Text(after.implementCount, format: .number))
                    }
                }
                if old.load.status != new.load.status, old.load.value != nil, new.load.value != nil {
                    difference(
                        "Estimated load", "scalemass", Text(old.load.status == .estimated ? "Yes" : "No"),
                        Text(new.load.status == .estimated ? "Yes" : "No"))
                }

                let summary = context(old, new)
                if !summary.isEmpty { Text(verbatim: summary).font(.subheadline).foregroundStyle(.secondary) }
                if showsDetails {
                    values(old, equipment: change.previousEquipment, title: "Previous prescription")
                    values(new, equipment: change.updatedEquipment, title: "Updated prescription")
                }
            } else if let new = change.updated {
                values(new, equipment: change.updatedEquipment, title: "Added exercise")
            } else if let old = change.previous {
                values(old, equipment: change.previousEquipment, title: "Removed exercise")
            }
            HStack {
                if change.origin.hasPrefix("suggestion.") {
                    Label("Accepted suggestion", systemImage: "checkmark.circle")
                }
                Spacer(minLength: 8)
                Text(change.date, style: .time).monospacedDigit()
            }.font(.caption).foregroundStyle(.secondary)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
    }

    private func difference(_ title: LocalizedStringKey, _ symbol: String, _ old: some View, _ new: some View)
        -> some View
    {
        let label = Label(title, systemImage: symbol).font(.subheadline.weight(.medium))
        let values = HStack(alignment: .firstTextBaseline, spacing: 6) {
            old.foregroundStyle(.secondary)
            Image(systemName: "arrow.right").font(.caption).accessibilityHidden(true)
            new.fontWeight(.bold).foregroundStyle(.tint)
        }
        return ViewThatFits(in: .horizontal) {
            HStack {
                label.fixedSize()
                Spacer(minLength: 10)
                values.fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                label
                values
            }
        }.accessibilityElement(children: .combine).accessibilityIdentifier("prescriptionDifference")
    }

    private func context(_ old: ExercisePrescription, _ new: ExercisePrescription) -> String {
        var parts: [String] = []
        if old.sets == new.sets {
            if let count = new.sets {
                parts.append(String(localized: "\(count) sets", locale: locale))
            } else {
                parts.append(String(localized: "Routine default set count", locale: locale))
            }
        }
        if old.segments == new.segments { parts.append(segments(new)) }
        if old.load == new.load, let load = new.load.value {
            parts.append(TrainingDisplayFormat.load(load, locale: locale))
        }
        return parts.joined(separator: " · ")
    }

    private func segments(_ exercise: ExercisePrescription) -> String {
        exercise.segments.map { workoutSegmentLabel($0, locale: locale) }.joined(separator: " + ")
    }

    private func setCount(_ count: Int?) -> Text {
        if let count { Text(count, format: .number) } else { Text("Routine default set count") }
    }
    private func weight(_ load: PrescribedLoad) -> Text {
        if let value = load.value {
            Text(verbatim: TrainingDisplayFormat.load(value, locale: locale))
        } else {
            Text("Undefined load")
        }
    }
    private func optionalText(_ value: String?) -> Text {
        if let value { Text(verbatim: value) } else { Text("None") }
    }
    private func equipment(_ value: PrescriptionHistoryEntry.Equipment?) -> Text {
        switch value {
        case .generic(let kind): Text(kind.title)
        case .named(let name): Text(verbatim: name)
        case .unavailable(let id): Text("Removed equipment · \(id.uuidString)")
        case nil: Text("None")
        }
    }

    private func values(
        _ exercise: ExercisePrescription, equipment: PrescriptionHistoryEntry.Equipment?, title: LocalizedStringKey
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(verbatim: exercise.name).font(.headline)
            LabeledContent("Equipment") { self.equipment(equipment) }
            if let variant = exercise.variant { Text(verbatim: variant) }
            if let station = exercise.station { Text(verbatim: station) }
            if let color = exercise.bandColor { BandColorLabel(color: color) }
            if let sets = exercise.sets {
                Text(verbatim: TrainingDisplayFormat.prescription(exercise, sets: sets, locale: locale))
            } else {
                Text("Routine default set count")
                Text(verbatim: TrainingDisplayFormat.segments(exercise.segments, locale: locale))
            }
            if exercise.perSide { Text("Per side") }
            if let load = exercise.load.value {
                Text(verbatim: TrainingDisplayFormat.load(load, locale: locale))
                Text(load.representation.title).font(.caption)
                if load.implementCount > 1 { LabeledContent("Dumbbells used", value: load.implementCount.formatted()) }
                if case .estimated = exercise.load { Text("Estimated load") }
            } else {
                Text("Undefined load")
            }
        }
    }
}
