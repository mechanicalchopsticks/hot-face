import Foundation
import Testing
import TrainingDomain
import TrainingRepositories

actor SimulatedPrivateBackupTransport: PrivateBackupTransport {
    private var account: BackupAccount?
    private var failure: PrivateBackupError?
    private var failAsset: BackupManifest.Asset?
    private var assets: [BackupAccount: [UUID: [BackupManifest.Asset: Data]]] = [:]
    private var published: [BackupAccount: [UUID: BackupManifest]] = [:]

    init(account: BackupAccount?) { self.account = account }

    func setFailure(_ failure: PrivateBackupError?, on asset: BackupManifest.Asset? = nil) {
        self.failure = failure
        failAsset = asset
    }

    func currentAccount() throws -> BackupAccount {
        guard let account else { throw PrivateBackupError.accountUnavailable }
        return account
    }

    private func verifyAccount(_ requested: BackupAccount) throws {
        guard try currentAccount() == requested else { throw PrivateBackupError.accountChanged }
    }

    func upload(_ data: Data, asset: BackupManifest.Asset, backupID: UUID, account: BackupAccount) throws {
        try verifyAccount(account)
        if let failure, failAsset == nil || failAsset == asset { throw failure }
        assets[account, default: [:]][backupID, default: [:]][asset] = data
    }

    func publish(_ manifest: BackupManifest) throws {
        try verifyAccount(manifest.account)
        guard manifest.assets.allSatisfy({ assets[manifest.account]?[manifest.id]?[$0.asset] != nil }) else {
            throw PrivateBackupError.corruptBackup
        }
        published[manifest.account, default: [:]][manifest.id] = manifest
    }

    func manifests(account: BackupAccount) throws -> [BackupManifest] {
        try verifyAccount(account)
        return Array(published[account, default: [:]].values)
    }

    func uploadedAssets(for id: UUID, account: BackupAccount) -> Set<BackupManifest.Asset> {
        Set(assets[account]?[id]?.keys.map { $0 } ?? [])
    }
}

struct PrivateBackupTests {
    static let account = BackupAccount(identifier: "account-a")
    static let configuration = BackupConfiguration(weightProgressionMode: .aggressive)
    static let date = Date(timeIntervalSince1970: 1000)

    static func temporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    @Test func capturesCommittedStoreAndConfigurationBeforeLaterEdits() throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CoordinatedModelStore(trainingDirectory: directory)
        let gym = try #require(store.createGym(name: "Original").gyms.first)
        var routine = ManualRoutine(gymID: gym.id)
        routine.plan = RoutinePlan(
            name: "Routine",
            days: [
                RoutineDay(name: "Day", exercises: [ExercisePrescription(name: "Row", segments: [.repetitions(10)])])
            ])
        try store.saveRoutine(routine)
        let snapshot = try BackupSnapshot(
            store: store, configuration: Self.configuration, account: Self.account, date: Self.date)
        _ = try store.createGym(name: "Later")
        let restoredDirectory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: restoredDirectory) }
        try snapshot.data(for: .database).write(to: restoredDirectory.appendingPathComponent("training.store"))
        let reopened = CoordinatedModelStore(trainingDirectory: restoredDirectory)
        #expect(try reopened.gymCatalog().gyms.map(\.name) == ["Original"])
        #expect(try reopened.activeRoutine()?.plan.name == "Routine")
        #expect(
            try JSONDecoder().decode(BackupConfiguration.self, from: snapshot.data(for: .configuration))
                == Self.configuration)
        #expect(snapshot.manifest.createdAt == Self.date)
        #expect(snapshot.manifest.schemaVersion == BackupManifest.currentSchemaVersion)
        #expect(snapshot.manifest.assets.count == 2)
    }

    @Test func interruptedUploadNeverPublishesIncompleteBackup() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let snapshot = try BackupSnapshot(
            store: CoordinatedModelStore(trainingDirectory: directory), configuration: Self.configuration,
            account: Self.account, date: Self.date)
        let transport = SimulatedPrivateBackupTransport(account: Self.account)
        let publisher = PrivateBackupPublisher(transport: transport)
        await transport.setFailure(.offline, on: .configuration)
        await #expect(throws: PrivateBackupError.offline) { try await publisher.publish(snapshot) }
        #expect(await transport.uploadedAssets(for: snapshot.manifest.id, account: Self.account) == [.database])
        #expect(try await transport.manifests(account: Self.account).isEmpty)
        await transport.setFailure(nil)
        let published = try await publisher.publish(snapshot)
        #expect(try await transport.manifests(account: Self.account) == [published])
    }
}
