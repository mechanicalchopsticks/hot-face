import Foundation

public protocol BackupAccountBinding: Sendable {
    func load() async throws -> BackupAccount?
    func save(_ account: BackupAccount) async throws
}

// The binding belongs to this installation, not to a backed-up account database.
// Persist it separately so a relaunch or restore cannot silently authorize another account.
public actor FileBackupAccountBinding: BackupAccountBinding {
    private let url: URL

    public init(url: URL) { self.url = url }

    public func load() throws -> BackupAccount? {
        do { return try JSONDecoder().decode(BackupAccount.self, from: Data(contentsOf: url)) } catch let error
            as CocoaError
            where error.code == .fileReadNoSuchFile
        { return nil }
    }

    public func save(_ account: BackupAccount) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(account).write(to: url, options: .atomic)
    }
}
