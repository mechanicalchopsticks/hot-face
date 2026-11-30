import CryptoKit
import Foundation
import TrainingDomain

public enum PrivateBackupError: Error, Equatable, Sendable {
    case databaseCopyFailed(Int32)
    case corruptBackup
    case unsupportedVersion
    case accountUnavailable
    case accountChanged
    case offline
    case quotaExceeded
    case backupInProgress
}

public struct BackupAccount: Codable, Hashable, Sendable {
    public let identifier: String

    public init(identifier: String) { self.identifier = identifier }
}

public struct BackupConfiguration: Codable, Equatable, Sendable {
    public let weightProgressionMode: WeightProgressionMode

    public init(weightProgressionMode: WeightProgressionMode) {
        self.weightProgressionMode = weightProgressionMode
    }
}

public struct BackupManifest: Codable, Equatable, Identifiable, Sendable {
    public enum Asset: String, Codable, CaseIterable, Sendable {
        case database, configuration
    }

    public struct Integrity: Codable, Equatable, Sendable {
        public let asset: Asset
        public let byteCount: Int
        public let sha256: String

        init(asset: Asset, data: Data) {
            self.asset = asset
            byteCount = data.count
            sha256 = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        }
    }

    public static let currentFormatVersion = 1
    public static let currentSchemaVersion = 5
    public let id: UUID
    public let createdAt: Date
    public let account: BackupAccount
    public let formatVersion: Int
    public let schemaVersion: Int
    public let assets: [Integrity]
}

public struct BackupSnapshot: Sendable {
    public let manifest: BackupManifest
    private let assets: [BackupManifest.Asset: Data]

    public init(store: CoordinatedModelStore, configuration: BackupConfiguration, account: BackupAccount, date: Date)
        throws
    {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let database = directory.appendingPathComponent("training.store")
        try store.copyDatabase(to: database)
        let assets: [BackupManifest.Asset: Data] = [
            .database: try Data(contentsOf: database),
            .configuration: try JSONEncoder().encode(configuration),
        ]
        self.assets = assets
        manifest = BackupManifest(
            id: UUID(), createdAt: date, account: account, formatVersion: BackupManifest.currentFormatVersion,
            schemaVersion: BackupManifest.currentSchemaVersion,
            assets: BackupManifest.Asset.allCases.compactMap { asset in
                assets[asset].map { BackupManifest.Integrity(asset: asset, data: $0) }
            })
    }

    public func data(for asset: BackupManifest.Asset) throws -> Data {
        guard let data = assets[asset] else { throw PrivateBackupError.corruptBackup }
        return data
    }
}

// The adapter must scope every operation to the supplied account and expose only published manifests.
public protocol PrivateBackupTransport: Sendable {
    func currentAccount() async throws -> BackupAccount
    func upload(_ data: Data, asset: BackupManifest.Asset, backupID: UUID, account: BackupAccount) async throws
    func publish(_ manifest: BackupManifest) async throws
    func manifests(account: BackupAccount) async throws -> [BackupManifest]
    func download(asset: BackupManifest.Asset, backupID: UUID, account: BackupAccount) async throws -> Data
    // Remove the manifest first, so interruption cannot expose a partly deleted backup.
    func removeBackup(id: UUID, account: BackupAccount) async throws
}

public struct PrivateBackupPublisher: Sendable {
    private let transport: any PrivateBackupTransport

    public init(transport: any PrivateBackupTransport) { self.transport = transport }

    public func publish(_ snapshot: BackupSnapshot) async throws -> BackupManifest {
        let manifest = snapshot.manifest
        for asset in manifest.assets {
            guard try await transport.currentAccount() == manifest.account else {
                throw PrivateBackupError.accountChanged
            }
            try await transport.upload(
                snapshot.data(for: asset.asset), asset: asset.asset, backupID: manifest.id, account: manifest.account)
        }
        guard try await transport.currentAccount() == manifest.account else { throw PrivateBackupError.accountChanged }
        // A manifest is the publication boundary. Uploaded assets alone are never restorable.
        try await transport.publish(manifest)
        return manifest
    }
}
