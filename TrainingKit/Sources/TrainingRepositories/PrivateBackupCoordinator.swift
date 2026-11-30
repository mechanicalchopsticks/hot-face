import Foundation
import TrainingDomain

public struct BackupStatus: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case pending, upToDate, offline, quotaExceeded, accountUnavailable, accountChanged, failed
    }

    public let account: BackupAccount?
    public let backups: [BackupManifest]
    public var latest: BackupManifest? { backups.first }
    public let state: State
}

public actor PrivateBackupCoordinator {
    public typealias SnapshotFactory = @Sendable (BackupAccount, Date) throws -> BackupSnapshot
    public typealias Sleep = @Sendable (Duration) async throws -> Void
    public static let retainedBackupCount = 3
    public static let checkInterval: Duration = .seconds(900)
    public static let retryInterval: Duration = .seconds(60)

    private let transport: any PrivateBackupTransport
    private let binding: any BackupAccountBinding
    private let clock: any WorkoutClock
    private let makeSnapshot: SnapshotFactory
    private var checking = false
    private var running = false
    public private(set) var status = BackupStatus(account: nil, backups: [], state: .pending)

    public init(
        transport: any PrivateBackupTransport, binding: any BackupAccountBinding, clock: any WorkoutClock,
        makeSnapshot: @escaping SnapshotFactory
    ) {
        self.transport = transport
        self.binding = binding
        self.clock = clock
        self.makeSnapshot = makeSnapshot
    }

    // The lifecycle owner starts this task independently of any workout. Cancellation stops polling;
    // starting it again also retries work that remained local while the app was closed.
    public func run(sleep: @escaping Sleep = { try await Task.sleep(for: $0) }) async {
        guard !running else { return }
        running = true
        defer { running = false }
        while !Task.isCancelled {
            await refresh()
            do {
                try await sleep(status.state == .upToDate ? Self.checkInterval : Self.retryInterval)
            } catch { return }
        }
    }

    // Call only after the user explicitly confirms that the local training data belongs to
    // the newly selected account (or restores its backup). Merely signing in never uploads it.
    public func authorizeCurrentAccount(_ expected: BackupAccount) async throws {
        guard !checking else { throw PrivateBackupError.backupInProgress }
        checking = true
        defer { checking = false }
        guard try await transport.currentAccount() == expected else { throw PrivateBackupError.accountChanged }
        try await binding.save(expected)
        status = BackupStatus(account: expected, backups: [], state: .pending)
    }

    // Foreground and connectivity events can request a retry without waiting for the polling interval.
    public func refresh() async {
        guard !checking else { return }
        checking = true
        defer { checking = false }
        var account: BackupAccount?
        var backups: [BackupManifest] = []
        do {
            let current = try await transport.currentAccount()
            account = current
            backups = status.account == current ? status.backups : []
            status = BackupStatus(account: current, backups: backups, state: .pending)
            backups = Self.sorted(try await transport.manifests(account: current).filter { $0.account == current })
            if let bound = try await binding.load() {
                guard bound == current else {
                    // The user can inspect the new account's copies but must explicitly choose what to do.
                    status = BackupStatus(account: current, backups: backups, state: .accountChanged)
                    return
                }
            } else {
                try await binding.save(current)
            }
            status = BackupStatus(account: current, backups: backups, state: .pending)
            try Task.checkCancellation()
            let snapshot = try makeSnapshot(current, clock.now)
            var state = BackupStatus.State.upToDate
            if backups.first?.assets != snapshot.manifest.assets {
                let published = try await PrivateBackupPublisher(transport: transport).publish(snapshot)
                backups = Self.sorted(backups + [published])
                // Local writes can continue during transfer; do not label newer work as backed up.
                let afterUpload = try makeSnapshot(current, clock.now)
                if afterUpload.manifest.assets != published.assets { state = .pending }
            }
            // Only renew retention after a complete publication or a confirmed unchanged snapshot.
            // Preserve unsupported manifests for a newer app rather than deleting them blindly.
            let supported = backups.filter {
                $0.formatVersion == BackupManifest.currentFormatVersion
                    && (1...BackupManifest.currentSchemaVersion).contains($0.schemaVersion)
            }
            for obsolete in supported.dropFirst(Self.retainedBackupCount) {
                guard try await transport.currentAccount() == current else { throw PrivateBackupError.accountChanged }
                try await transport.removeBackup(id: obsolete.id, account: current)
                backups.removeAll { $0.id == obsolete.id }
            }
            guard try await transport.currentAccount() == current else { throw PrivateBackupError.accountChanged }
            status = BackupStatus(account: current, backups: backups, state: state)
        } catch {
            let state: BackupStatus.State
            switch error {
            case PrivateBackupError.offline: state = .offline
            case PrivateBackupError.quotaExceeded: state = .quotaExceeded
            case PrivateBackupError.accountUnavailable: state = .accountUnavailable
            case PrivateBackupError.accountChanged: state = .accountChanged
            case is CancellationError: state = .pending
            default: state = .failed
            }
            if state == .accountChanged || state == .accountUnavailable {
                account = nil
                backups = []
            }
            status = BackupStatus(account: account, backups: backups, state: state)
        }
    }

    private static func sorted(_ manifests: [BackupManifest]) -> [BackupManifest] {
        manifests.sorted { ($0.createdAt, $0.id.uuidString) > ($1.createdAt, $1.id.uuidString) }
    }
}
