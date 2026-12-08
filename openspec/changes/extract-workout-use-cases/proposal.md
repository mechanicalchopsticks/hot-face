# Proposal

## Why

TrainingTabView, WorkoutSessionView and SessionControlIntent coordinate overlapping session actions.

## What Changes

- Share workout commands and reads through TrainingApplication.
- Preserve atomic writes, stale control handling and replay across entry points.

## Capabilities

### New Capabilities

None. This change preserves existing product requirements.

### Modified Capabilities

None.

## Impact

SessionCommands, OpenWorkout, shared controls and workout callers. See the [roadmap](../../refactoring-plan.md) for sequencing.
