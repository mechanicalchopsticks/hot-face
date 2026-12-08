# Proposal

## Why

Five cumulative schemas distribute the current models across five namespaces. Personal development can start from a clean store before gym profiles add more state.

## What Changes

- **BREAKING** Replace the historical V1–V5 chain with a single development baseline. A fresh installation may be required.
- Keep current records recoverable across launches and fail safely when a store cannot open.

## Capabilities

### New Capabilities

- `local-training-storage` covers clean initialization, recovery and non-destructive open failures.

### Modified Capabilities

None.

## Impact

TrainingSchemaV1–V5, TrainingRecordsV1, GymProfiles, shared storage and repository fixtures. Historical development stores are outside the compatibility window. No automatic deletion or reset is authorized.
