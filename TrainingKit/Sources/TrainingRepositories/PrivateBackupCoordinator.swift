import Foundation
import TrainingDomain

public struct BackupStatus: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case pending, upToDate, offline, quotaExceeded, accountUnavailable, accountChanged, failed
    }

    public let account: BackupAccount?
    public let latest: BackupManifest?
    public let state: State
}

public actor PrivateBackupCoordinator {
    public typealias SnapshotFactory = @Sendable (BackupAccount, Date) throws -> BackupSnapshot
    public typealias Sleep = @Sendable (Duration) async throws -> Void

    private let transport: any PrivateBackupTransport
    private let clock: any WorkoutClock
    private let makeSnapshot: SnapshotFactory
    private var checking = false
    private var running = false
    public private(set) var status = BackupStatus(account: nil, latest: nil, state: .pending)

    public init(transport: any PrivateBackupTransport, clock: any WorkoutClock, makeSnapshot: @escaping SnapshotFactory)
    {
        self.transport = transport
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
                try await sleep(status.state == .upToDate ? .seconds(900) : .seconds(60))
            } catch { return }
        }
    }

    // Foreground and connectivity events can request a retry without waiting for the polling interval.
    public func refresh() async {
        guard !checking else { return }
        checking = true
        defer { checking = false }
        var account: BackupAccount?
        var latest: BackupManifest?
        do {
            let current = try await transport.currentAccount()
            account = current
            latest = status.account == current ? status.latest : nil
            status = BackupStatus(account: current, latest: latest, state: .pending)
            latest = try await transport.manifests(account: current).filter { $0.account == current }.max {
                $0.createdAt < $1.createdAt
            }
            status = BackupStatus(account: current, latest: latest, state: .pending)
            try Task.checkCancellation()
            let snapshot = try makeSnapshot(current, clock.now)
            var state = BackupStatus.State.upToDate
            if latest?.assets != snapshot.manifest.assets {
                latest = try await PrivateBackupPublisher(transport: transport).publish(snapshot)
                // Local writes can continue during transfer; do not label newer work as backed up.
                let afterUpload = try makeSnapshot(current, clock.now)
                if afterUpload.manifest.assets != latest?.assets { state = .pending }
            }
            guard try await transport.currentAccount() == current else { throw PrivateBackupError.accountChanged }
            status = BackupStatus(account: current, latest: latest, state: state)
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
                latest = nil
            }
            status = BackupStatus(account: account, latest: latest, state: state)
        }
    }
}
