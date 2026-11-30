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
