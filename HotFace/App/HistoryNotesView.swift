import SwiftUI
import TrainingApplication

struct HistoryNotesView: View {
    enum Scope {
        case history([UUID: String])
        case session(WorkoutSummary)
    }

    let operations: NoteOperations
    let scope: Scope
    @Environment(\.calendar) private var calendar
    @Environment(\.timeZone) private var timeZone
    @State private var notes: [TrainingNote] = []
    @State private var editor: NoteEdit?
    @State private var failed = false

    private var sessionID: UUID? {
        if case .session(let session) = scope { return session.id }
        return nil
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                if case .session(let session) = scope {
                    Text(verbatim: "\(session.name) · \(session.snapshot.gymName)")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if failed {
                    Button("Could not load notes. Try again", action: reload)
                } else if notes.isEmpty {
                    ContentUnavailableView("No notes yet", systemImage: "note.text")
                } else {
                    dayGroups
                }
            }.padding(.horizontal, 16).padding(.vertical, 10)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle(sessionID == nil ? "Notes" : "Session notes")
        .toolbar { Button("Add note", systemImage: "plus") { editor = operations.draft(sessionID: sessionID) } }
        .onAppear(perform: reload)
        .sheet(item: $editor, onDismiss: reload) { edit in HistoryNoteEditor(edit: edit, save: operations.save) }
    }

    private var dayGroups: some View {
        var localCalendar = calendar
        localCalendar.timeZone = timeZone
        let days = Dictionary(grouping: notes) { localCalendar.startOfDay(for: $0.date) }
        let dateFormat = Date.FormatStyle.dateTime.weekday(.wide).day().month(.wide)
        return ForEach(days.sorted { $0.key > $1.key }, id: \.key) { day, notes in
            let currentYear = localCalendar.isDate(day, equalTo: .now, toGranularity: .year)
            Text(day, format: currentYear ? dateFormat : dateFormat.year())
                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                .padding(.leading, 2).padding(.top, 7).accessibilityAddTraits(.isHeader)
            ForEach(notes) { note in
                Button {
                    editor = NoteEdit(note: note)
                } label: {
                    VStack(alignment: .leading, spacing: 9) {
                        Text(verbatim: note.text).font(.body).multilineTextAlignment(.leading).lineLimit(3)
                        HStack(alignment: .lastTextBaseline) {
                            if case .history(let names) = scope {
                                if let id = note.sessionID {
                                    Label {
                                        if let name = names[id] { Text(verbatim: name) } else { Text("Session") }
                                    } icon: {
                                        Image(systemName: "figure.strengthtraining.traditional")
                                    }
                                    .foregroundStyle(.tint)
                                } else {
                                    Label("General", systemImage: "note.text")
                                }
                            }
                            Spacer(minLength: 8)
                            Text(note.date, style: .time).monospacedDigit().fixedSize(horizontal: true, vertical: false)
                        }.font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
                }
                .buttonStyle(.plain).accessibilityIdentifier("historyNoteCard")
            }
        }
    }

    private func reload() {
        do {
            notes = try operations.load(sessionID: sessionID)
            failed = false
        } catch { failed = true }
    }
}

private struct HistoryNoteEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var edit: NoteEdit
    let save: (NoteEdit) throws -> Void
    @State private var failed = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if edit.text != nil {
                        TextEditor(text: Binding(get: { edit.text ?? "" }, set: { edit.update($0) }))
                            .accessibilityLabel("Note text").frame(minHeight: 140)
                    } else {
                        Text("This note will be deleted when you save.")
                    }
                } header: {
                    Text(edit.date, format: .dateTime.day().month().year().hour().minute())
                }
                Section {
                    Button("Undo") { edit.undo() }.disabled(!edit.canUndo)
                    Button("Redo") { edit.redo() }.disabled(!edit.canRedo)
                    if edit.original != nil && edit.text != nil {
                        Button("Delete note", role: .destructive) { edit.update(nil) }
                    }
                }
            }
            .navigationTitle(edit.original == nil ? "Add note" : "Edit note")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            try save(edit)
                            dismiss()
                        } catch { failed = true }
                    }.disabled(!edit.canSave)
                }
            }
            .alert("Could not save note", isPresented: $failed) { Button("OK") {} }
        }
    }
}
