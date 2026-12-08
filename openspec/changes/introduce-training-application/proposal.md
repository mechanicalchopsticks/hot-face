# Proposal

## Why

OpenWorkout mixes a value projection with SwiftData access. Catalog workflows need a place for orchestration independent of storage.

## What Changes

- Add TrainingApplication and a test target with narrow read and write contracts.
- Separate portable projections from persistence mapping and adapt CoordinatedModelStore.

## Capabilities

### New Capabilities

None. This change preserves existing product requirements.

### Modified Capabilities

None.

## Impact

TrainingKit package graph, repository consumers, app and extension builds. See the [roadmap](../../refactoring-plan.md) for sequencing.
