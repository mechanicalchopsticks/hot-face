import Foundation
import SQLite3

// SQLite's backup transaction includes committed WAL pages without copying live sidecar files.
enum SQLiteBackup {
    static func copy(from source: URL, to destination: URL) throws {
        try withDatabase(at: source, flags: SQLITE_OPEN_READONLY) { input in
            try withDatabase(at: destination, flags: SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE) { output in
                guard let backup = sqlite3_backup_init(output, "main", input, "main") else {
                    throw PrivateBackupError.databaseCopyFailed(sqlite3_errcode(output))
                }
                let step = sqlite3_backup_step(backup, -1)
                let finish = sqlite3_backup_finish(backup)
                guard step == SQLITE_DONE, finish == SQLITE_OK else {
                    throw PrivateBackupError.databaseCopyFailed(step == SQLITE_DONE ? finish : step)
                }
            }
        }
    }

    static func validate(at url: URL) throws {
        // A downloaded WAL-mode store may not yet have sidecars. Open only the temporary
        // copy read-write so SQLite can initialize them before checking its integrity.
        try withDatabase(at: url, flags: SQLITE_OPEN_READWRITE) { database in
            // A valid but empty SQLite file is not a SwiftData training store.
            guard
                try scalar(
                    database, sql: "SELECT count(*) FROM sqlite_master WHERE name = 'Z_METADATA' AND type = 'table'")
                    == "1",
                try scalar(database, sql: "PRAGMA integrity_check") == "ok"
            else { throw PrivateBackupError.corruptBackup }
        }
    }

    private static func scalar(_ database: OpaquePointer, sql: String) throws -> String {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK,
            sqlite3_step(statement) == SQLITE_ROW, let value = sqlite3_column_text(statement, 0)
        else { throw PrivateBackupError.corruptBackup }
        let result = String(cString: value)
        guard sqlite3_step(statement) == SQLITE_DONE else { throw PrivateBackupError.corruptBackup }
        return result
    }

    private static func withDatabase<T>(
        at url: URL, flags: Int32, _ operation: (OpaquePointer) throws -> T
    ) throws -> T {
        var database: OpaquePointer?
        let result = sqlite3_open_v2(url.path, &database, flags, nil)
        defer { sqlite3_close(database) }
        guard result == SQLITE_OK, let database else { throw PrivateBackupError.databaseCopyFailed(result) }
        return try operation(database)
    }
}
