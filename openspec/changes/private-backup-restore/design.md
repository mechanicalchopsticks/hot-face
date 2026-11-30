# Design

## Context

See proposal.md for motivation. The app uses local storage as the operational source of truth. Two people use separate devices and Apple accounts. Backup is a recovery feature, not simultaneous editing across devices.

## Goals / Non-Goals

**Goals:** Create consistent private snapshots, publish only complete backups, and restore through validation without endangering current local data.

**Non-Goals:** Live CloudKit sync or a full-backup file export.

## Decisions

### Versioned snapshots in private CloudKit

Prepare a consistent local snapshot, upload its assets, then publish a versioned manifest only after all uploads succeed. The manifest identifies schema and integrity information. This avoids exposing incomplete backups as successful, unlike updating a single mutable cloud record in place.

### Local-first retry and status

Keep backup work separate from workout commands. Show the date of the last confirmed backup and any pending work. Retry after reconnection or account recovery without blocking an offline workout.

### Validate before replacement

Download and validate the selected backup, migrate it in a temporary store, then replace the live store only after validation. Retain a local pre-restore copy. This protects the current data from corrupt or older backups.

### Account isolation and retention

Use each person's private CloudKit database. Keep three published, supported backups per account (the latest and two previous copies). Check for changes every 15 minutes while the backup coordinator is running, retry pending or failed work every minute, and trigger an immediate check on foreground or connectivity recovery. Publish the new manifest before pruning older manifests; interrupted uploads leave every previous published backup intact. Do not delete unsupported newer-format manifests.

Persist the authorized account identifier separately from the training database and its backups. After the current account changes, show only that account's published manifests and pause automatic publication until the user explicitly authorizes the current local data for that account or restores one of its backups and authorizes the restored data. Signing out keeps the local training data and account binding. Never merge or restore automatically. The transport must verify the account on every operation, including publication, download and deletion.

## Risks / Trade-offs

- iCloud unavailable, quota exceeded, or account changed -> keep local training usable and show pending or failed status.
- Snapshot schema changes -> version manifests and test migration with frozen earlier data.
- Restore interrupted -> leave the live store untouched until the replacement is ready.

## Migration Plan

Prototype Settings states with sample dates first. Add CloudKit capability when developer membership is available. Test interruption, corrupt backups, older schemas, and two account identities before production validation in `private-distribution-validation`.

## Implementation Status

The Settings prototype was approved. Snapshot, retry, restoration and retention logic are exercised with an account-scoped simulated transport in TrainingKit tests. Real CloudKit capabilities, the private container and two-account device verification remain pending until Apple Developer Program membership is available. The live app must not present simulated copies as confirmed iCloud backups.

### Integration boundary

The application will supply the account-scoped `PrivateBackupTransport`, the training store directory, a persistent `FileBackupAccountBinding` outside the backed-up store, and the current `WeightProgressionMode` to the coordinator. The coordinator performs the background checks; the Settings view will consume its account, confirmed manifests and state. After an explicitly confirmed restore the app must apply the restored configuration, refresh store-dependent views and workout controls, and resume the coordinator. Suspend backup work during restoration. The retained local recovery copy includes the previous store and configuration.
