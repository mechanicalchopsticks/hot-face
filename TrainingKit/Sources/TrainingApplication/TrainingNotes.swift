import Foundation
import TrainingDomain

public struct TrainingNote: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let date: Date
    public let sessionID: UUID?
    public let exerciseID: UUID?
    public let text: String

    package init(id: UUID, date: Date, sessionID: UUID?, exerciseID: UUID?, text: String) {
        self.id = id
        self.date = date
        self.sessionID = sessionID
        self.exerciseID = exerciseID
        self.text = text
    }
}

public struct NoteEdit: Identifiable, Sendable {
    public let id: UUID
    public let date: Date
    public let sessionID: UUID?
    public let original: TrainingNote?
    public private(set) var text: String?
    private var undoStack: [String?] = []
    private var redoStack: [String?] = []

    public init(note: TrainingNote) {
        id = note.id
        date = note.date
        sessionID = note.sessionID
        original = note
        text = note.text
    }

    public init(date: Date, sessionID: UUID? = nil) {
        id = UUID()
        self.date = date
        self.sessionID = sessionID
        original = nil
        text = ""
    }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }
    public var canSave: Bool {
        guard let text else { return original != nil }
        return text != original?.text && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// A nil draft stages deletion. It can be undone until the editor saves.
    public mutating func update(_ value: String?) {
        guard value != text else { return }
        undoStack.append(text)
        redoStack.removeAll()
        text = value
    }

    public mutating func undo() {
        guard !undoStack.isEmpty else { return }
        redoStack.append(text)
        text = undoStack.removeLast()
    }

    public mutating func redo() {
        guard !redoStack.isEmpty else { return }
        undoStack.append(text)
        text = redoStack.removeLast()
    }
}

public enum NoteEditError: Error {
    case emptyText, changedSinceOpening
}

public protocol NoteManaging {
    func notes(sessionID: UUID?) throws -> [TrainingNote]
    func saveNote(_ edit: NoteEdit) throws
}

public struct NoteOperations {
    private let clock: any WorkoutClock
    private let open: () throws -> any NoteManaging

    public init(clock: any WorkoutClock, open: @escaping () throws -> any NoteManaging) {
        self.clock = clock
        self.open = open
    }

    public func load(sessionID: UUID? = nil) throws -> [TrainingNote] {
        try open().notes(sessionID: sessionID)
    }

    public func draft(sessionID: UUID?) -> NoteEdit {
        NoteEdit(date: clock.now, sessionID: sessionID)
    }

    public func save(_ edit: NoteEdit) throws { try open().saveNote(edit) }
}
