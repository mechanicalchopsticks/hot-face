# Proposal

## Why

Live Activity updates, HealthKit, audio and notifications currently share coordination with UI and intent code.

## What Changes

- Isolate platform effects behind injectable contracts and iOS implementations.
- Exercise degraded operation and locked controls on device.

## Capabilities

### New Capabilities

None. This change preserves existing product requirements.

### Modified Capabilities

None.

## Impact

SessionActivity, HealthWorkoutController, workout audio, notification scheduling and targets. See the [roadmap](../../refactoring-plan.md) for sequencing.
