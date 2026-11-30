import Foundation
import Testing
import TrainingDomain

@testable import TrainingRepositories

private actor UploadPause {
    private var started = false
    private var waitingForStart: CheckedContinuation<Void, Never>?
    private var waitingForRelease: CheckedContinuation<Void, Never>?

    func pause() async {
        started = true
        waitingForStart?.resume()
        waitingForStart = nil
        await withCheckedContinuation { waitingForRelease = $0 }
    }

    func waitUntilPaused() async {
        guard !started else { return }
        await withCheckedContinuation { waitingForStart = $0 }
    }

    func release() {
        waitingForRelease?.resume()
        waitingForRelease = nil
    }
}

actor SimulatedPrivateBackupTransport: PrivateBackupTransport {
    private var account: BackupAccount?
    private var failure: PrivateBackupError?
    private var failAsset: BackupManifest.Asset?
    private var uploadPause: UploadPause?
    private var assets: [BackupAccount: [UUID: [BackupManifest.Asset: Data]]] = [:]
    private var published: [BackupAccount: [UUID: BackupManifest]] = [:]

    init(account: BackupAccount?) { self.account = account }

    func setFailure(_ failure: PrivateBackupError?, on asset: BackupManifest.Asset? = nil) {
        self.failure = failure
        failAsset = asset
    }

    fileprivate func pauseNextUpload(using pause: UploadPause) { uploadPause = pause }

    func switchAccount(to account: BackupAccount?) { self.account = account }

    func currentAccount() throws -> BackupAccount {
        guard let account else { throw PrivateBackupError.accountUnavailable }
        return account
    }

    private func verifyAccount(_ requested: BackupAccount) throws {
        guard try currentAccount() == requested else { throw PrivateBackupError.accountChanged }
    }

    func upload(_ data: Data, asset: BackupManifest.Asset, backupID: UUID, account: BackupAccount) async throws {
        try verifyAccount(account)
        if let pause = uploadPause {
            uploadPause = nil
            await pause.pause()
            try verifyAccount(account)
        }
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

    func download(asset: BackupManifest.Asset, backupID: UUID, account: BackupAccount) throws -> Data {
        try verifyAccount(account)
        if let failure, failAsset == nil || failAsset == asset { throw failure }
        guard published[account]?[backupID] != nil, let data = assets[account]?[backupID]?[asset] else {
            throw PrivateBackupError.corruptBackup
        }
        return data
    }

    func replaceAsset(_ data: Data, asset: BackupManifest.Asset, backupID: UUID, account: BackupAccount) {
        assets[account, default: [:]][backupID, default: [:]][asset] = data
    }

    func removeBackup(id: UUID, account: BackupAccount) throws {
        try verifyAccount(account)
        published[account]?[id] = nil
        assets[account]?[id] = nil
    }

    func uploadedAssets(for id: UUID, account: BackupAccount) -> Set<BackupManifest.Asset> {
        Set(assets[account]?[id]?.keys.map { $0 } ?? [])
    }
}

private final class BackupTestClock: WorkoutClock, @unchecked Sendable {
    private let lock = NSLock()
    private var value: Date
    var now: Date { lock.withLock { value } }
    init(now: Date) { value = now }
    func advance() { lock.withLock { value = value.addingTimeInterval(60) } }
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

    @Test func automaticallyRetriesOfflineAndPreservesConfirmedDateWhileTrainingContinues() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let transport = SimulatedPrivateBackupTransport(account: Self.account)
        let clock = BackupTestClock(now: Self.date)
        let coordinator = PrivateBackupCoordinator(
            transport: transport,
            binding: FileBackupAccountBinding(url: directory.appendingPathComponent("account.json")),
            clock: clock
        ) {
            account, date in
            try BackupSnapshot(
                store: CoordinatedModelStore(trainingDirectory: directory), configuration: Self.configuration,
                account: account, date: date)
        }
        await coordinator.refresh()
        let first = try #require(await coordinator.status.latest)
        clock.advance()
        _ = try CoordinatedModelStore(trainingDirectory: directory).createGym(name: "Offline gym")
        await transport.setFailure(.offline, on: .configuration)
        // The retry loop uses an injected sleeper so no real time has to elapse.
        await coordinator.run { interval in
            let status = await coordinator.status
            if status.state == .offline {
                #expect(interval == .seconds(60))
                #expect(status.latest == first)
                #expect(try await transport.manifests(account: Self.account) == [first])
                _ = try CoordinatedModelStore(trainingDirectory: directory).createGym(name: "Second offline gym")
                await transport.setFailure(nil)
            } else {
                #expect(interval == .seconds(900))
                #expect(status.state == .upToDate)
                #expect(status.latest?.id != first.id)
                throw CancellationError()
            }
        }
        #expect(try await transport.manifests(account: Self.account).count == 2)
        #expect(try CoordinatedModelStore(trainingDirectory: directory).gymCatalog().gyms.count == 2)
    }

    @Test func localWritesContinueWhileTheTransportIsSuspended() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let transport = SimulatedPrivateBackupTransport(account: Self.account)
        let coordinator = PrivateBackupCoordinator(
            transport: transport,
            binding: FileBackupAccountBinding(url: directory.appendingPathComponent("account.json")),
            clock: BackupTestClock(now: Self.date)
        ) {
            account, date in
            try BackupSnapshot(
                store: CoordinatedModelStore(trainingDirectory: directory), configuration: Self.configuration,
                account: account, date: date)
        }
        let pause = UploadPause()
        await transport.pauseNextUpload(using: pause)
        let backup = Task { await coordinator.refresh() }
        await pause.waitUntilPaused()
        #expect(await coordinator.status.state == .pending)
        let saved = Result {
            try CoordinatedModelStore(trainingDirectory: directory).createGym(name: "While uploading")
        }
        await pause.release()
        await backup.value
        #expect(try saved.get().gyms.count == 1)
        #expect(await coordinator.status.state == .pending)
        #expect(await coordinator.status.latest != nil)
        await coordinator.refresh()
        #expect(await coordinator.status.state == .upToDate)
    }

    @Test func quotaAndMissingAccountDoNotReportAnUnconfirmedBackup() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let transport = SimulatedPrivateBackupTransport(account: nil)
        let coordinator = PrivateBackupCoordinator(
            transport: transport,
            binding: FileBackupAccountBinding(url: directory.appendingPathComponent("account.json")),
            clock: BackupTestClock(now: Self.date)
        ) {
            account, date in
            try BackupSnapshot(
                store: CoordinatedModelStore(trainingDirectory: directory), configuration: Self.configuration,
                account: account, date: date)
        }
        await coordinator.refresh()
        #expect(await coordinator.status.state == .accountUnavailable)
        #expect(await coordinator.status.latest == nil)
        await transport.switchAccount(to: Self.account)
        await transport.setFailure(.quotaExceeded)
        await coordinator.refresh()
        #expect(await coordinator.status.state == .quotaExceeded)
        #expect(await coordinator.status.latest == nil)
        await transport.setFailure(nil)
        await coordinator.refresh()
        #expect(await coordinator.status.state == .upToDate)
        #expect(await coordinator.status.latest != nil)
    }

    @Test func restoresFrozenV2StoreAndRetainsCurrentLocalDatabase() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let recovery = directory.appendingPathComponent("Recovery")
        let store = CoordinatedModelStore(trainingDirectory: directory)
        _ = try store.createGym(name: "Local gym")
        let old = try #require(
            Bundle.module.url(forResource: "closed-session-v2", withExtension: "store", subdirectory: "Fixtures"))
        let database = try Data(contentsOf: old)
        let configuration = try JSONEncoder().encode(Self.configuration)
        let manifest = BackupManifest(
            id: UUID(), createdAt: Self.date, account: Self.account, formatVersion: 1, schemaVersion: 2,
            assets: [.init(asset: .database, data: database), .init(asset: .configuration, data: configuration)])
        let transport = SimulatedPrivateBackupTransport(account: Self.account)
        try await transport.upload(database, asset: .database, backupID: manifest.id, account: Self.account)
        try await transport.upload(configuration, asset: .configuration, backupID: manifest.id, account: Self.account)
        try await transport.publish(manifest)
        let priorConfiguration = BackupConfiguration(weightProgressionMode: .conservative)
        let result = try await PrivateBackupRestorer(transport: transport).restore(
            manifest, trainingDirectory: directory, recoveryDirectory: recovery,
            currentConfiguration: priorConfiguration)
        let reopened = CoordinatedModelStore(trainingDirectory: directory)
        #expect(try reopened.gymCatalog().gyms.map(\.name) == ["Fixture gym"])
        #expect(try reopened.workoutHistory().sessions.count == 1)
        #expect(result.configuration == Self.configuration)
        let previous = CoordinatedModelStore(trainingDirectory: result.previousCopy)
        #expect(try previous.gymCatalog().gyms.map(\.name) == ["Local gym"])
        let oldConfiguration = try Data(contentsOf: result.previousCopy.appendingPathComponent("configuration.json"))
        #expect(try JSONDecoder().decode(BackupConfiguration.self, from: oldConfiguration) == priorConfiguration)
    }

    @Test func restoreFailuresLeaveLiveStoreUntouched() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CoordinatedModelStore(trainingDirectory: directory)
        _ = try store.createGym(name: "Original backup")
        let snapshot = try BackupSnapshot(
            store: store, configuration: Self.configuration, account: Self.account, date: Self.date)
        _ = try store.createGym(name: "New local data")
        let recovery = directory.appendingPathComponent("Recovery")
        let transport = SimulatedPrivateBackupTransport(account: Self.account)
        let manifest = try await PrivateBackupPublisher(transport: transport).publish(snapshot)
        let restorer = PrivateBackupRestorer(transport: transport)
        await transport.setFailure(.offline, on: .configuration)
        await #expect(throws: PrivateBackupError.offline) {
            try await restorer.restore(
                manifest, trainingDirectory: directory, recoveryDirectory: recovery,
                currentConfiguration: Self.configuration)
        }
        await transport.setFailure(nil)
        await transport.replaceAsset(Data([1, 2, 3]), asset: .database, backupID: manifest.id, account: Self.account)
        await #expect(throws: PrivateBackupError.corruptBackup) {
            try await restorer.restore(
                manifest, trainingDirectory: directory, recoveryDirectory: recovery,
                currentConfiguration: Self.configuration)
        }
        let invalidData = Data([1, 2, 3])
        let configuration = try snapshot.data(for: .configuration)
        let invalid = BackupManifest(
            id: UUID(), createdAt: Self.date, account: Self.account, formatVersion: 1, schemaVersion: 5,
            assets: [.init(asset: .database, data: invalidData), .init(asset: .configuration, data: configuration)])
        try await transport.upload(invalidData, asset: .database, backupID: invalid.id, account: Self.account)
        try await transport.upload(configuration, asset: .configuration, backupID: invalid.id, account: Self.account)
        try await transport.publish(invalid)
        await #expect(throws: PrivateBackupError.corruptBackup) {
            try await restorer.restore(
                invalid, trainingDirectory: directory, recoveryDirectory: recovery,
                currentConfiguration: Self.configuration)
        }
        #expect(try CoordinatedModelStore(trainingDirectory: directory).gymCatalog().gyms.count == 2)
        #expect(!FileManager.default.fileExists(atPath: recovery.path))
    }

    @Test func retentionKeepsPreviousCopiesUntilRenewalIsPublished() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = CoordinatedModelStore(trainingDirectory: directory)
        let transport = SimulatedPrivateBackupTransport(account: Self.account)
        let clock = BackupTestClock(now: Self.date)
        let coordinator = PrivateBackupCoordinator(
            transport: transport,
            binding: FileBackupAccountBinding(url: directory.appendingPathComponent("account.json")),
            clock: clock
        ) { account, date in
            try BackupSnapshot(
                store: CoordinatedModelStore(trainingDirectory: directory), configuration: Self.configuration,
                account: account, date: date)
        }
        for index in 1...3 {
            _ = try store.createGym(name: "Gym \(index)")
            await coordinator.refresh()
            clock.advance()
        }
        let previous = await coordinator.status.backups
        #expect(previous.count == 3)
        _ = try store.createGym(name: "Renewal")
        await transport.setFailure(.offline, on: .configuration)
        await coordinator.refresh()
        #expect(await coordinator.status.backups == previous)
        #expect(Set(try await transport.manifests(account: Self.account).map(\.id)) == Set(previous.map(\.id)))
        await transport.setFailure(nil)
        await coordinator.refresh()
        let renewed = await coordinator.status.backups
        #expect(renewed.count == 3)
        #expect(Array(renewed.dropFirst()) == Array(previous.prefix(2)))
        #expect(renewed.first?.id != previous.first?.id)
        #expect(Set(try await transport.manifests(account: Self.account).map(\.id)) == Set(renewed.map(\.id)))
    }

    @Test func accountBindingSurvivesRelaunchAndDoesNotUploadFormerAccountData() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let otherDirectory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: otherDirectory) }
        let bindingURL = directory.appendingPathComponent("account.json")
        let other = BackupAccount(identifier: "account-b")
        let transport = SimulatedPrivateBackupTransport(account: Self.account)
        let clock = BackupTestClock(now: Self.date)
        func reopen() -> PrivateBackupCoordinator {
            PrivateBackupCoordinator(
                transport: transport, binding: FileBackupAccountBinding(url: bindingURL), clock: clock
            ) { account, date in
                try BackupSnapshot(
                    store: CoordinatedModelStore(trainingDirectory: directory), configuration: Self.configuration,
                    account: account, date: date)
            }
        }
        _ = try CoordinatedModelStore(trainingDirectory: directory).createGym(name: "Account A gym")
        let initial = reopen()
        await initial.refresh()
        let first = try #require(await initial.status.latest)
        await transport.switchAccount(to: other)
        let otherStore = CoordinatedModelStore(trainingDirectory: otherDirectory)
        _ = try otherStore.createGym(name: "Account B gym")
        let otherSnapshot = try BackupSnapshot(
            store: otherStore, configuration: Self.configuration, account: other, date: Self.date)
        let otherManifest = try await PrivateBackupPublisher(transport: transport).publish(otherSnapshot)
        let relaunched = reopen()
        await relaunched.refresh()
        #expect(await relaunched.status.state == .accountChanged)
        #expect(await relaunched.status.account == other)
        #expect(await relaunched.status.backups == [otherManifest])
        await #expect(throws: PrivateBackupError.accountChanged) {
            try await transport.manifests(account: Self.account)
        }
        await #expect(throws: PrivateBackupError.accountChanged) {
            try await PrivateBackupRestorer(transport: transport).restore(
                first, trainingDirectory: directory, recoveryDirectory: directory.appendingPathComponent("Recovery"),
                currentConfiguration: Self.configuration)
        }
        #expect(
            try CoordinatedModelStore(trainingDirectory: directory).gymCatalog().gyms.first?.name == "Account A gym")
        #expect(try await transport.manifests(account: other) == [otherManifest])
        // An explicit restore from B, followed by authorization, permits B only.
        _ = try await PrivateBackupRestorer(transport: transport).restore(
            otherManifest, trainingDirectory: directory,
            recoveryDirectory: directory.appendingPathComponent("Recovery"),
            currentConfiguration: Self.configuration)
        try await relaunched.authorizeCurrentAccount(other)
        clock.advance()
        await relaunched.refresh()
        #expect(await relaunched.status.state == .upToDate)
        #expect(try await FileBackupAccountBinding(url: bindingURL).load() == other)
        #expect(
            try CoordinatedModelStore(trainingDirectory: directory).gymCatalog().gyms.first?.name == "Account B gym")
        await transport.switchAccount(to: Self.account)
        await relaunched.refresh()
        #expect(await relaunched.status.state == .accountChanged)
        #expect(await relaunched.status.backups == [first])
        #expect(try await transport.manifests(account: Self.account) == [first])
    }

    @Test func accountSwitchDuringUploadCannotPublishForEitherAccount() async throws {
        let directory = try Self.temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let transport = SimulatedPrivateBackupTransport(account: Self.account)
        let other = BackupAccount(identifier: "account-b")
        let coordinator = PrivateBackupCoordinator(
            transport: transport,
            binding: FileBackupAccountBinding(url: directory.appendingPathComponent("account.json")),
            clock: BackupTestClock(now: Self.date)
        ) { account, date in
            try BackupSnapshot(
                store: CoordinatedModelStore(trainingDirectory: directory), configuration: Self.configuration,
                account: account, date: date)
        }
        let pause = UploadPause()
        await transport.pauseNextUpload(using: pause)
        let backup = Task { await coordinator.refresh() }
        await pause.waitUntilPaused()
        await transport.switchAccount(to: other)
        await pause.release()
        await backup.value
        #expect(await coordinator.status.state == .accountChanged)
        #expect(await coordinator.status.backups.isEmpty)
        await coordinator.refresh()
        #expect(await coordinator.status.state == .accountChanged)
        #expect(try await transport.manifests(account: other).isEmpty)
        await transport.switchAccount(to: Self.account)
        #expect(try await transport.manifests(account: Self.account).isEmpty)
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
