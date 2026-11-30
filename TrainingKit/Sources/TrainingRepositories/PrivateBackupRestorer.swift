import Foundation
import SwiftData

public struct BackupRestoreResult: Sendable {
    public let configuration: BackupConfiguration
    public let previousCopy: URL
}

public struct PrivateBackupRestorer: Sendable {
    private let transport: any PrivateBackupTransport

    public init(transport: any PrivateBackupTransport) { self.transport = transport }

    public func restore(
        _ manifest: BackupManifest, trainingDirectory: URL, recoveryDirectory: URL,
        currentConfiguration: BackupConfiguration
    ) async throws -> BackupRestoreResult {
        guard manifest.formatVersion == BackupManifest.currentFormatVersion,
            (1...BackupManifest.currentSchemaVersion).contains(manifest.schemaVersion)
        else { throw PrivateBackupError.unsupportedVersion }
        guard manifest.assets.count == BackupManifest.Asset.allCases.count,
            Set(manifest.assets.map(\.asset)) == Set(BackupManifest.Asset.allCases)
        else { throw PrivateBackupError.corruptBackup }
        try await verifyAccount(manifest.account)
        guard try await transport.manifests(account: manifest.account).contains(manifest) else {
            throw PrivateBackupError.corruptBackup
        }

        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: temporary) }
        let database = temporary.appendingPathComponent("training.store")
        var restoredConfiguration: BackupConfiguration?
        for expected in manifest.assets {
            try await verifyAccount(manifest.account)
            let data = try await transport.download(
                asset: expected.asset, backupID: manifest.id, account: manifest.account)
            guard BackupManifest.Integrity(asset: expected.asset, data: data) == expected else {
                throw PrivateBackupError.corruptBackup
            }
            switch expected.asset {
            case .database: try data.write(to: database)
            case .configuration:
                restoredConfiguration = try JSONDecoder().decode(BackupConfiguration.self, from: data)
            }
        }
        guard let restoredConfiguration else { throw PrivateBackupError.corruptBackup }
        try SQLiteBackup.validate(at: database)
        let temporaryStore = CoordinatedModelStore(trainingDirectory: temporary)
        try temporaryStore.validateBackupContents()
        try SQLiteBackup.validate(at: database)
        try Task.checkCancellation()
        try await verifyAccount(manifest.account)
        try Task.checkCancellation()

        let previous = recoveryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: previous, withIntermediateDirectories: true)
        // Preserve the previous preference alongside the database before the live replacement.
        try JSONEncoder().encode(currentConfiguration).write(to: previous.appendingPathComponent("configuration.json"))
        let live = CoordinatedModelStore(trainingDirectory: trainingDirectory)
        try live.replaceDatabase(from: database, retaining: previous.appendingPathComponent("training.store"))
        return BackupRestoreResult(configuration: restoredConfiguration, previousCopy: previous)
    }

    private func verifyAccount(_ account: BackupAccount) async throws {
        guard try await transport.currentAccount() == account else { throw PrivateBackupError.accountChanged }
    }
}

extension CoordinatedModelStore {
    fileprivate func validateBackupContents() throws {
        // Opening the temporary store performs existing SwiftData migrations. Decode all persisted
        // domain payloads before permitting a replacement, not just the SQLite page structure.
        try withContext { context in
            typealias V1 = TrainingSchemaV1
            for gym in try context.fetch(FetchDescriptor<V1.Gym>()) { _ = try gym.equipment }
            for routine in try context.fetch(FetchDescriptor<V1.Routine>()) { _ = try routine.plan }
            for cycle in try context.fetch(FetchDescriptor<V1.Cycle>()) { _ = cycle.orderedDayIDs }
            for session in try context.fetch(FetchDescriptor<V1.Session>()) { _ = try session.prescription }
            for set in try context.fetch(FetchDescriptor<V1.PerformedSet>()) { _ = try set.performance }
            for rating in try context.fetch(FetchDescriptor<V1.Rating>()) { _ = rating.effort }
            _ = try context.fetch(FetchDescriptor<V1.Progression>())
            for change in try context.fetch(FetchDescriptor<V1.PrescriptionChange>()) {
                _ = try change.previous
                _ = try change.updated
            }
            _ = try context.fetch(FetchDescriptor<V1.Note>())
            for receipt in try context.fetch(FetchDescriptor<TrainingSchemaV2.CommandReceipt>()) {
                _ = try receipt.command
            }
            _ = try context.fetch(FetchDescriptor<TrainingSchemaV3.GymSelection>())
            for inventory in try context.fetch(FetchDescriptor<TrainingSchemaV4.InventoryRecord>()) {
                _ = try inventory.inventory
            }
            _ = try context.fetch(FetchDescriptor<TrainingSchemaV5.RetiredGym>())
        }
    }
}
