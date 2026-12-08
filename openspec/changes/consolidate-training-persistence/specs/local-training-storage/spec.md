# Local training storage

## ADDED Requirements

### Requirement: Clean initialization and recovery
HotFace SHALL support a clean local start and preserve data written by the current storage format across launches, offline and across workout entry points.

#### Scenario: First launch without a store
- **WHEN** the user opens HotFace offline with no local store
- **THEN** the user can create a gym and routine and begin a workout without importing prior data

#### Scenario: Return after a locked workout action
- **WHEN** a locked control records a set and the user reopens the app
- **THEN** the same gym, routine and workout are available with that set recorded exactly once

### Requirement: Non-destructive storage failures
HotFace SHALL report an inaccessible or unreadable existing store without silently deleting, replacing or resetting it.

#### Scenario: An existing store cannot be opened
- **WHEN** the app fails to open existing training data
- **THEN** it reports the failure and leaves the stored data available for recovery
- **AND** it does not present an empty replacement as a successful load
