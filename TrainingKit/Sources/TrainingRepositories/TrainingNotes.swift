import Foundation
import SwiftData
import TrainingApplication

public typealias TrainingNote = TrainingApplication.TrainingNote
public typealias NoteEdit = TrainingApplication.NoteEdit
public typealias NoteEditError = TrainingApplication.NoteEditError

extension TrainingNote {
    init(_ record: TrainingSchemaV1.Note) {
        self.init(
            id: record.id, date: record.date, sessionID: record.sessionID, exerciseID: record.exerciseID,
            text: record.text)
    }
}

extension CoordinatedModelStore: NoteManaging {
    public func notes(sessionID: UUID? = nil) throws -> [TrainingNote] {
        try withContext { try Self.notes(in: $0, sessionID: sessionID) }
    }

    static func notes(in context: ModelContext, sessionID: UUID? = nil) throws -> [TrainingNote] {
        var query = FetchDescriptor<TrainingSchemaV1.Note>(
            sortBy: [SortDescriptor(\.date, order: .reverse), SortDescriptor(\.id)])
        if let sessionID { query.predicate = #Predicate { $0.sessionID == sessionID } }
        return try context.fetch(query).map(TrainingNote.init)
    }

    public func saveNote(_ edit: NoteEdit) throws {
        try withContext { context in
            let id = edit.id
            let query = FetchDescriptor<TrainingSchemaV1.Note>(predicate: #Predicate { $0.id == id })
            let record = try context.fetch(query).first
            if record?.text == edit.text { return }
            guard record.map(TrainingNote.init) == edit.original else { throw NoteEditError.changedSinceOpening }
            if let text = edit.text {
                guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw NoteEditError.emptyText
                }
                if let record {
                    record.text = text
                } else {
                    if let sessionID = edit.sessionID {
                        let query = FetchDescriptor<TrainingSchemaV1.Session>(
                            predicate: #Predicate { $0.id == sessionID && $0.finishedAt != nil })
                        guard try context.fetchCount(query) == 1 else { throw SessionCommandError.sessionNotFound }
                    }
                    context.insert(
                        TrainingSchemaV1.Note(id: id, date: edit.date, text: text, sessionID: edit.sessionID))
                }
            } else if let record {
                context.delete(record)
            }
            try context.save()
        }
    }
}
