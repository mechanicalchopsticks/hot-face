import SwiftUI
import TrainingDomain
import TrainingInterface
import TrainingRepositories

@Observable
@MainActor
private final class GymSettingsModel {
    private(set) var catalog: GymCatalog?

    func update(_ action: (CoordinatedModelStore) throws -> GymCatalog) throws {
        catalog = try action(TrainingStorage.openStore())
    }
}

struct GymSettingsView: View {
    let startRoutine: (UUID) -> Void
    @State private var model = GymSettingsModel()
    @State private var addingGym = false
    @State private var showingBackupPreview = false
    @State private var path: [UUID] = []
    @State private var loadFailed = false

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if let catalog = model.catalog {
                    List {
                        if catalog.gyms.isEmpty {
                            ContentUnavailableView {
                                Label("No gym configured", systemImage: "building.2")
                            } actions: {
                                Button("Add gym") { addingGym = true }
                                    .buttonStyle(.borderedProminent)
                            }
                        } else {
                            let others = catalog.gyms.filter { $0.id != catalog.activeGymID }.sorted {
                                $0.name.localizedStandardCompare($1.name) == .orderedAscending
                            }
                            if let active = catalog.gyms.first(where: { $0.id == catalog.activeGymID }) {
                                Section("Gyms") {
                                    Button {
                                        path.append(active.id)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 6) {
                                            HStack {
                                                Label("Active gym", systemImage: "checkmark.circle.fill")
                                                    .font(.subheadline.weight(.semibold))
                                                Spacer()
                                                Image(systemName: "chevron.right").accessibilityHidden(true)
                                            }
                                            Text(verbatim: active.name).font(.title2.bold())
                                        }.foregroundStyle(.white).padding(.vertical, 4).contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text(verbatim: active.name))
                                    .accessibilityValue(Text("Active gym"))
                                    .listRowBackground(
                                        Rectangle().fill(Color(red: 0.16, green: 0.30, blue: 0.75).gradient))
                                }
                            }
                            if !others.isEmpty {
                                Section {
                                    ForEach(others) { gym in
                                        NavigationLink(value: gym.id) {
                                            Label {
                                                Text(verbatim: gym.name)
                                            } icon: {
                                                Image(systemName: "building.2")
                                            }
                                            .labelStyle(ExerciseEditorLabelStyle())
                                        }
                                    }
                                } header: {
                                    if catalog.activeGymID == nil { Text("Gyms") }
                                }
                            }
                        }
                        Section("Training") { WeightProgressionPicker(showsScope: true) }
                        if ProcessInfo.processInfo.environment["HOTFACE_BACKUP_PREVIEW"] == "1" {
                            Section {
                                Button("Backup and restore", systemImage: "icloud") { showingBackupPreview = true }
                            }
                        }
                    }
                    .listSectionSpacing(14)
                    .toolbar {
                        if !catalog.gyms.isEmpty {
                            ToolbarItem(placement: .primaryAction) {
                                Button("Add gym", systemImage: "plus") { addingGym = true }
                            }
                        }
                    }
                } else if loadFailed {
                    ContentUnavailableView {
                        Label("Could not load gyms", systemImage: "exclamationmark.triangle")
                    } actions: {
                        Button("Try again", action: load)
                    }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: UUID.self) { gymID in
                if let gym = model.catalog?.gyms.first(where: { $0.id == gymID }) {
                    GymProfileView(gym: gym, startRoutine: startRoutine, model: model) { replacement in
                        path = []
                        if let replacement { startRoutine(replacement) }
                    }
                }
            }
            .sheet(isPresented: $showingBackupPreview) { BackupPreviewView() }
            .sheet(isPresented: $addingGym) {
                GymNameEditor(title: "Add gym") { name in
                    try model.update { try $0.createGym(name: name) }
                }
            }
            .task { load() }
        }
    }

    private func load() {
        do {
            try model.update { try $0.gymCatalog() }
            loadFailed = false
        } catch {
            loadFailed = true
        }
    }
}

private struct GymProfileView: View {
    enum Editor: Identifiable {
        case name, deleteGym
        case inventory(GymInventory.Kind)
        case equipment(EquipmentDescription?)

        var id: String {
            switch self {
            case .inventory(let kind): "inventory-\(kind)"
            case .name: "name"
            case .deleteGym: "deleteGym"
            case .equipment(let existing): existing?.id.uuidString ?? "newEquipment"
            }
        }
    }

    let gym: GymProfile
    let startRoutine: (UUID) -> Void
    @State private var openSessionID: UUID?
    @State private var confirmingSelection = false
    let model: GymSettingsModel
    @Environment(\.locale) private var locale
    @State private var editor: Editor?
    @State private var selectionFailed = false
    let didDelete: (UUID?) -> Void
    @State private var deletionFailed = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    Label {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: gym.name).font(.headline)
                            if model.catalog?.activeGymID == gym.id {
                                Text("Active gym").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    } icon: {
                        Image(systemName: model.catalog?.activeGymID == gym.id ? "checkmark.circle.fill" : "building.2")
                    }.labelStyle(ExerciseEditorLabelStyle())
                    Spacer()
                    Button("Rename gym", systemImage: "pencil") { editor = .name }
                        .labelStyle(.iconOnly).buttonStyle(.borderless).frame(minWidth: 44, minHeight: 44)
                }
                if model.catalog?.activeGymID != gym.id {
                    Button("Set as active gym") { confirmingSelection = true }
                }
            }
            Section("Shared weights") {
                ForEach(GymInventory.Kind.allCases, id: \.self) { kind in
                    Button {
                        editor = .inventory(kind)
                    } label: {
                        HStack {
                            Text(kind.title)
                            Spacer()
                            let ranges = weightRanges(gym.inventory[kind])
                            if ranges.isEmpty {
                                Text("No weights").foregroundStyle(.secondary)
                            } else {
                                Text(verbatim: ranges).foregroundStyle(.secondary).monospacedDigit()
                                    .multilineTextAlignment(.trailing)
                            }
                            disclosure
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }
            Section("Equipment") {
                ForEach(gym.equipment) { item in
                    Button {
                        editor = .equipment(item)
                    } label: {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(verbatim: item.name).font(.headline)
                                Text(item.kind.title).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let station = item.station {
                                Text(verbatim: station).font(.subheadline).foregroundStyle(.secondary)
                                    .multilineTextAlignment(.trailing)
                            }
                            disclosure
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                Button("Add equipment", systemImage: "plus") { editor = .equipment(nil) }
            }
            Section {
                Button("Delete gym", role: .destructive) {
                    do {
                        try TrainingStorage.openStore().checkGymDeletion(gym.id)
                        editor = .deleteGym
                    } catch RoutineEditorError.openSession(let id) { openSessionID = id } catch {
                        deletionFailed = true
                    }
                }
            }
        }
        .listSectionSpacing(14)
        .navigationTitle("Gym")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editor) { editor in
            switch editor {
            case .deleteGym:
                let replacements =
                    model.catalog?.activeGymID == gym.id ? (model.catalog?.gyms ?? []).filter { $0.id != gym.id } : []
                GymDeletionView(gym: gym, replacements: replacements) { replacement in
                    do {
                        try model.update { try $0.deleteGym(gym.id, replacingWith: replacement) }
                        self.editor = nil
                        didDelete(replacement)
                    } catch RoutineEditorError.openSession(let id) {
                        self.editor = nil
                        openSessionID = id
                    } catch {
                        self.editor = nil
                        deletionFailed = true
                    }
                }
            case .name:
                GymNameEditor(title: "Rename gym", name: gym.name) { name in
                    try model.update { try $0.renameGym(gym.id, name: name) }
                }
            case .inventory(let kind):
                InventoryEditor(kind: kind, weights: gym.inventory[kind], locale: locale) { weights in
                    try model.update { try $0.saveInventory(weights, for: kind, in: gym.id) }
                    self.editor = nil
                }
            case .equipment(let existing):
                EquipmentEditor(existing: existing, gymName: gym.name, locale: locale) { item in
                    try model.update { try $0.saveEquipment(item, in: gym.id, updatingExisting: existing != nil) }
                } onDelete: { id in
                    try model.update { try $0.deleteEquipment(id, in: gym.id) }
                }
            }
        }
        .confirmationDialog("Switch gyms?", isPresented: $confirmingSelection, titleVisibility: .visible) {
            Button("Set as active gym", action: selectGym)
        } message: {
            Text("Your active routine will be archived. Start a new routine in the selected gym.")
        }
        .resolveOpenSession($openSessionID)
        .alert("Could not delete gym", isPresented: $deletionFailed) { Button("OK") {} }
        .alert("Could not select gym", isPresented: $selectionFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    private var disclosure: some View {
        Image(systemName: "chevron.right").font(.caption.weight(.semibold))
            .foregroundStyle(.tertiary).accessibilityHidden(true)
    }

    private func weightRanges(_ weights: [InventoryWeight]) -> String {
        [ExerciseLoad.Unit.kg, .lb].compactMap { unit in
            let amounts = weights.filter { $0.unit == unit }.map(\.amount)
            guard let lowest = amounts.min(), let highest = amounts.max() else { return nil }
            let start = TrainingDisplayFormat.editableWeight(lowest, locale: locale)
            if lowest == highest { return "\(start) \(unit.rawValue)" }
            let end = TrainingDisplayFormat.editableWeight(highest, locale: locale)
            return "\(start)–\(end) \(unit.rawValue)"
        }.joined(separator: "\n")
    }

    private func selectGym() {
        do {
            try model.update { try $0.selectGym(gym.id) }
            startRoutine(gym.id)
        } catch RoutineEditorError.openSession(let id) {
            openSessionID = id
        } catch {
            selectionFailed = true
        }
    }
}

private struct GymDeletionView: View {
    @Environment(\.dismiss) private var dismiss
    let gym: GymProfile
    let replacements: [GymProfile]
    let confirm: (UUID?) -> Void
    @State private var replacement: UUID?

    var body: some View {
        NavigationStack {
            Form {
                Text(
                    "Remove \(gym.name) from training? Its routines will be archived and its history will be preserved."
                )
                if !replacements.isEmpty {
                    Picker("Replacement gym", selection: $replacement) {
                        Text("Choose a gym").tag(nil as UUID?)
                        ForEach(replacements) { Text(verbatim: $0.name).tag(Optional($0.id)) }
                    }
                }
                Button("Delete gym", role: .destructive) { confirm(replacement) }
                    .disabled(!replacements.isEmpty && replacement == nil)
            }
            .navigationTitle("Delete gym")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
}

private struct GymNameEditor: View {
    @Environment(\.dismiss) private var dismiss
    let title: LocalizedStringKey
    @State var name = ""
    let onSave: (String) throws -> Void
    @State private var saveFailed = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Gym name", text: $name)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .alert("Could not save gym", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func save() {
        do {
            try onSave(name)
            dismiss()
        } catch {
            saveFailed = true
        }
    }
}

struct WeightProgressionPicker: View {
    var showsScope = false
    @WeightProgressionPreference private var mode

    var body: some View {
        Picker(selection: $mode) {
            Text("Conservative").tag(WeightProgressionMode.conservative)
            Text("Aggressive").tag(WeightProgressionMode.aggressive)
        } label: {
            if showsScope {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Weight progression").font(.headline)
                    Text("All exercises").font(.subheadline).foregroundStyle(.secondary)
                }
            } else {
                Text("Weight progression (all exercises)")
            }
        }
        .pickerStyle(.menu)
        .accessibilityIdentifier("weightProgressionMode")
    }
}
